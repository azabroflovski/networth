defmodule Networth.JobsTest do
  use Networth.DataCase

  alias Networth.Jobs

  defp in_an_hour, do: DateTime.add(DateTime.utc_now(), 3600)
  defp jobs, do: DB.all("SELECT kind, key, state, attempt, run_at > now() AS later FROM jobs")
  defp make_due, do: DB.query!("UPDATE jobs SET run_at = now() WHERE state = 'pending'")

  test "a job runs once its time has come, and records what it did" do
    {:ok, later} = Jobs.enqueue("jobs.prune", %{}, at: in_an_hour())
    assert later.state == "pending"
    assert Jobs.drain() == 0

    make_due()
    assert Jobs.drain() == 1
    assert %{state: "done", attempt: 1, result: %{"deleted" => 0}} = Jobs.get(later.id)
  end

  test "a periodic job queues its next run under its name" do
    {:ok, _} = Jobs.enqueue("jobs.prune")
    assert Jobs.drain() == 1

    assert Enum.sort_by(jobs(), & &1.state) == [
             %{kind: "jobs.prune", key: nil, state: "done", attempt: 1, later: false},
             %{kind: "jobs.prune", key: "jobs.prune", state: "pending", attempt: 0, later: true}
           ]
  end

  test "a key keeps a second pending job out, not a later one" do
    {:ok, first} = Jobs.enqueue("jobs.prune", %{}, key: "once")
    {:ok, again} = Jobs.enqueue("jobs.prune", %{}, key: "once", at: in_an_hour())
    assert again.id == first.id

    Jobs.drain()
    {:ok, next} = Jobs.enqueue("jobs.prune", %{}, key: "once")
    assert next.id != first.id
  end

  test "a job queued in a transaction that rolls back does not exist" do
    {:error, :undone} =
      DB.transaction(fn ->
        {:ok, _} = Jobs.enqueue("jobs.prune")
        DB.rollback(:undone)
      end)

    assert jobs() == []
  end

  @tag capture_log: true
  test "a failing job is retried later, and fails after its last attempt" do
    {:ok, job} = Jobs.enqueue("workspace.purge", %{"no" => "workspace"})

    Jobs.drain()
    assert %{state: "pending", attempt: 1, errors: [error]} = retried = Jobs.get(job.id)
    assert error["error"] =~ "FunctionClauseError"
    assert DateTime.compare(retried.run_at, DateTime.utc_now()) == :gt

    for _ <- 2..job.max_attempts do
      make_due()
      Jobs.drain()
    end

    assert %{state: "failed", attempt: 5, errors: errors} = Jobs.get(job.id)
    assert length(errors) == 5
  end

  test "a cancelled job does not run" do
    {:ok, job} = Jobs.enqueue("jobs.prune", %{}, key: "maybe")
    assert Jobs.cancel("maybe") == :ok
    assert Jobs.drain() == 0
    assert %{state: "cancelled"} = Jobs.get(job.id)
  end

  test "trigger runs a periodic kind's queued run now" do
    {:ok, queued} = Jobs.enqueue("jobs.prune", %{}, key: "jobs.prune", at: in_an_hour())
    assert {:ok, %{id: id}} = Jobs.trigger("jobs.prune")
    assert id == queued.id
    assert Jobs.drain() == 1

    assert_raise ArgumentError, fn -> Jobs.trigger("workspace.purge") end
  end

  test "run runs a job here and returns it as it ended" do
    assert {:ok, %{kind: "sessions.expire", state: "done", result: %{"deleted" => 0}}} =
             Jobs.run("sessions.expire")
  end

  test "the periodic kinds are queued once each" do
    :ok = Jobs.schedule_periodic()
    :ok = Jobs.schedule_periodic()

    assert jobs() |> Enum.map(& &1.key) |> Enum.sort() == Enum.sort(Jobs.periodic())
  end

  @tag capture_log: true
  test "a job lost with its runner goes back to the queue" do
    {:ok, job} = Jobs.enqueue("jobs.prune")
    [_] = Jobs.claim(1)

    :ok = Jobs.rescue_orphans()
    assert %{state: "running"} = Jobs.get(job.id)

    # Its kind may run 5 minutes; a minute past that it was lost.
    DB.query!("UPDATE jobs SET started_at = now() - interval '5 minutes 30 seconds'")
    :ok = Jobs.rescue_orphans()
    assert %{state: "running"} = Jobs.get(job.id)

    DB.query!("UPDATE jobs SET started_at = now() - interval '6 minutes 30 seconds'")
    :ok = Jobs.rescue_orphans()
    assert %{state: "pending", errors: [%{"error" => "lost" <> _}]} = Jobs.get(job.id)
  end

  test "a job handed back by a stopping runner waits as if it had not started" do
    {:ok, job} = Jobs.enqueue("jobs.prune")
    [running] = Jobs.claim(1)

    :ok = Jobs.release(running)
    assert %{state: "pending", attempt: 0, errors: [], started_at: nil} = Jobs.get(job.id)
    assert Jobs.drain() == 1
  end

  test "prune deletes finished jobs after a month" do
    {:ok, old} = Jobs.enqueue("jobs.prune", %{}, key: "old")
    {:ok, recent} = Jobs.enqueue("jobs.prune", %{}, key: "recent")
    {:ok, waiting} = Jobs.enqueue("jobs.prune", %{}, key: "waiting", at: in_an_hour())
    Jobs.drain()
    DB.query!("UPDATE jobs SET finished_at = now() - interval '31 days' WHERE id = $1", [old.id])

    assert Jobs.prune() == 1
    assert Jobs.get(old.id) == nil
    assert Jobs.get(recent.id)
    assert Jobs.get(waiting.id)
  end

  describe "what a workspace sees" do
    test "the visible kinds, before anything ran" do
      %{scope: scope} = register!()

      assert [
               %{kind: "rates.fetch", last_run_at: nil, running: false},
               %{kind: "recurring.post", last_run_at: nil, failed: false, posted: 0}
             ] =
               scope
               |> Jobs.overview()
               |> Enum.map(&Map.merge(Map.delete(&1, :about), &1.about |> atomize()))
    end

    test "a member asks for a run: queued once, then not again for 10 minutes" do
      %{scope: scope} = register!()
      other = register!()

      assert {:ok, %{running: true, requestable_at: %DateTime{}}} =
               Jobs.request(scope, "recurring.post")

      assert {:error, {:rate_limited, seconds}} = Jobs.request(scope, "recurring.post")
      assert seconds in 590..600
      assert {:ok, _} = Jobs.request(other.scope, "recurring.post")

      assert {:error, :not_found} = Jobs.request(scope, "sessions.expire")
      assert {:error, :not_found} = Jobs.request(scope, "nope")

      assert Jobs.drain() == 2

      assert %{running: false, failed: false, last_run_at: %DateTime{}} =
               Jobs.status(scope, "recurring.post")
    end

    test "a scoped kind's run asked by another workspace is not shown" do
      %{scope: scope} = register!()
      other = register!()
      {:ok, _} = Jobs.request(other.scope, "recurring.post")
      Jobs.drain()

      assert %{last_run_at: nil} = Jobs.status(scope, "recurring.post")
      assert %{last_run_at: %DateTime{}} = Jobs.status(other.scope, "recurring.post")
    end
  end

  defp atomize(about), do: Map.new(about, fn {k, v} -> {String.to_atom(k), v} end)

  # The runner also queues the periodic kinds; fetching rates fails here,
  # with no bank to ask, and says so in the log.
  @tag capture_log: true
  test "the runner runs a queued job without being asked" do
    start_supervised!(Networth.Jobs.Runner)
    {:ok, job} = Jobs.enqueue("jobs.prune", %{}, key: "now")

    assert eventually(fn -> Jobs.get(job.id).state == "done" end)

    stop_supervised!(Networth.Jobs.Runner)
    assert eventually(fn -> Task.Supervisor.children(Networth.Jobs.Tasks) == [] end)
  end

  defp eventually(check, tries \\ 50) do
    cond do
      check.() -> true
      tries == 0 -> false
      true -> Process.sleep(20) && eventually(check, tries - 1)
    end
  end
end
