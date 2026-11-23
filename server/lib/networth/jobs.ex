defmodule Networth.Jobs do
  @moduledoc """
  Background work queued in the database (table `jobs`, DECISIONS «Фоновые
  задачи»).

  `enqueue/3` puts a job in with the SQL of the caller, inside its
  transaction when there is one: a job exists exactly when the change that
  needs it committed. `Networth.Jobs.Runner` runs the jobs whose time has
  come; `drain/0` runs them in the calling process (tests, a console).

  A kind is `resource.verb` with the function it runs, given the job's args
  and returning `:ok`, `{:ok, result}` (a map, kept for whoever looks) or
  `{:error, reason}`. A failure is retried after a growing pause, up to the
  kind's attempts. A job runs at least once, so a kind must be safe to run
  again. A periodic kind (`every`) is queued under its own name as the key
  and queues its next run itself; `trigger/1` runs it now.

  A kind with `visible` is shown to a workspace (`overview/1`): when it last
  ran, how it went, what it did there (`about`), and any member may ask
  for a run (`request/2`), at most once every 10 minutes per workspace. A
  `scoped` kind run on request does that workspace's part only.
  """

  alias Networth.{Auth, DB, Rates, Recurring, Scope, Workspaces}
  alias Networth.Jobs.Job

  require Logger

  @channel "jobs"
  @columns "id, kind, args, key, state, run_at, attempt, max_attempts, errors, result, inserted_at, started_at, finished_at"
  @defaults %{
    every: nil,
    timeout: :timer.minutes(5),
    max_attempts: 5,
    visible: false,
    scoped: false,
    about: &__MODULE__.nothing_about/2
  }
  @request_every_minutes 10
  # A runner stops a job at its kind's timeout, so one still running this
  # much later was lost with its runner (a server stopped mid-job).
  @lost_after_timeout :timer.minutes(1)
  @kept_days 30

  defp kinds do
    %{
      "sessions.expire" => %{
        run: fn _ -> {:ok, %{"deleted" => Auth.delete_expired_sessions()}} end,
        every: :timer.hours(1)
      },
      "recurring.post" => %{
        run: &Recurring.post_auto/1,
        every: :timer.hours(1),
        visible: true,
        scoped: true,
        about: fn scope, done ->
          %{"posted" => (done && get_in(done.result, ["posted", scope.workspace_id])) || 0}
        end
      },
      "rates.fetch" => %{run: &Rates.fetch/1, every: :timer.hours(1), visible: true},
      "workspace.purge" => %{run: &Workspaces.purge/1, timeout: :timer.minutes(15)},
      "jobs.prune" => %{run: fn _ -> {:ok, %{"deleted" => prune()}} end, every: :timer.hours(24)}
    }
  end

  defp kind!(name), do: Map.merge(@defaults, Map.fetch!(kinds(), name))

  @doc "Every kind, by name."
  def names, do: kinds() |> Map.keys() |> Enum.sort()

  @doc "The periodic kinds, by name."
  def periodic, do: for({name, %{every: every}} <- kinds(), every != nil, do: name)

  @doc """
  Queues a job of `kind` with `args` (a map, stored as JSON). Options: `at:`
  when to run it (default now), `key:` no other pending or running job has
  it; when one does, that one is returned.
  """
  def enqueue(kind, args \\ %{}, opts \\ []) do
    %{max_attempts: max_attempts} = kind!(kind)
    key = opts[:key]

    inserted =
      DB.one(
        """
        INSERT INTO jobs (kind, args, key, run_at, max_attempts)
        VALUES ($1, $2, $3, coalesce($4, now()), $5)
        ON CONFLICT (key) WHERE state IN ('pending', 'running') DO NOTHING
        RETURNING #{@columns}
        """,
        [kind, args, key, opts[:at], max_attempts],
        Job
      )

    cond do
      inserted ->
        notify()
        {:ok, inserted}

      existing = pending(key) ->
        {:ok, existing}

      # The holder of the key finished between the two statements.
      true ->
        enqueue(kind, args, opts)
    end
  end

  defp pending(key) do
    DB.one(
      "SELECT #{@columns} FROM jobs WHERE key = $1 AND state IN ('pending', 'running')",
      [key],
      Job
    )
  end

  @doc "Cancels the pending job with `key`, if any; a running one finishes."
  def cancel(key) do
    DB.query!(
      "UPDATE jobs SET state = 'cancelled', finished_at = now() WHERE key = $1 AND state = 'pending'",
      [key]
    )

    :ok
  end

  @doc "Runs a periodic kind now: its queued run is moved to now, or one is queued."
  def trigger(kind) do
    if kind!(kind).every == nil, do: raise(ArgumentError, "#{kind} is not periodic")

    DB.transaction(fn ->
      moved =
        DB.one(
          "UPDATE jobs SET run_at = now() WHERE key = $1 AND state = 'pending' RETURNING #{@columns}",
          [kind],
          Job
        )

      if moved do
        notify()
        moved
      else
        {:ok, job} = enqueue(kind, %{}, key: kind)
        job
      end
    end)
  end

  @doc "Queues each periodic kind that has no run queued."
  def schedule_periodic do
    for kind <- periodic(), do: {:ok, _} = enqueue(kind, %{}, key: kind)
    :ok
  end

  @doc """
  Runs every job whose time has come in the calling process, until none is
  left, and returns how many ran.
  """
  def drain(ran \\ 0) do
    case claim(1) do
      [] ->
        ran

      [job] ->
        execute(job)
        drain(ran + 1)
    end
  end

  @doc """
  Runs a job of `kind` here and now, through the queue, and returns it as it
  ended: a periodic kind's queued run (`trigger/1`), or a new job with
  `args`. `{:error, :running}` when a runner took it first.
  """
  def run(kind, args \\ %{}) do
    {:ok, job} = if kind!(kind).every, do: trigger(kind), else: enqueue(kind, args)

    case claim_where("id = $1", [job.id]) do
      [] ->
        {:error, :running}

      [job] ->
        execute(job)
        {:ok, get(job.id)}
    end
  end

  @doc "How `run/2` ended, in a line for a console."
  def describe({:ok, %Job{state: "done"} = job}),
    do: "#{job.kind}: done #{Jason.encode!(job.result)}"

  def describe({:ok, %Job{} = job}),
    do:
      "#{job.kind}: #{job.state} after attempt #{job.attempt}\n#{List.last(job.errors)["error"]}"

  def describe({:error, :running}), do: "a runner took it first: see the jobs table"

  def get(id), do: DB.one("SELECT #{@columns} FROM jobs WHERE id = $1", [id], Job)

  @doc "Marks up to `limit` jobs whose time has come as running and returns them."
  def claim(limit), do: claim_where("run_at <= now() ORDER BY run_at, id LIMIT $1", [limit])

  defp claim_where(condition, args) do
    DB.all(
      """
      UPDATE jobs SET state = 'running', attempt = attempt + 1, started_at = now(), finished_at = NULL
      WHERE id IN (
        SELECT id FROM jobs WHERE state = 'pending' AND #{condition} FOR UPDATE SKIP LOCKED)
      RETURNING #{@columns}
      """,
      args,
      Job
    )
  end

  @doc "Runs a claimed job and records how it went."
  def execute(%Job{} = job) do
    case perform(job) do
      {:ok, result} -> complete(job, result)
      {:error, error} -> fail(job, error)
    end
  end

  defp perform(job) do
    case kind!(job.kind).run.(job.args) do
      :ok -> {:ok, nil}
      {:ok, result} when is_map(result) or is_nil(result) -> {:ok, result}
      {:error, reason} -> {:error, inspect(reason)}
      other -> {:error, "unexpected return: #{inspect(other)}"}
    end
  rescue
    error -> {:error, Exception.format(:error, error, __STACKTRACE__)}
  catch
    kind, reason -> {:error, Exception.format(kind, reason, __STACKTRACE__)}
  end

  defp complete(job, result) do
    DB.transaction(fn ->
      DB.query!(
        """
        UPDATE jobs SET state = 'done', result = $3, finished_at = now()
        WHERE id = $1 AND attempt = $2 AND state = 'running'
        """,
        [job.id, job.attempt, result]
      )

      queue_next(job)
    end)

    :ok
  end

  @doc """
  Records a failed attempt: the job is retried after a pause growing with
  the attempts, or fails for good after the last one.
  """
  def fail(%Job{} = job, error) do
    error = String.slice(error, 0, 4000)
    entry = [%{"attempt" => job.attempt, "at" => DateTime.utc_now(), "error" => error}]
    again = job.attempt < job.max_attempts

    DB.transaction(fn ->
      DB.query!(
        """
        UPDATE jobs SET state = $3, errors = errors || $4, finished_at = now(),
          run_at = CASE WHEN $3 = 'pending' THEN now() + make_interval(secs => $5) ELSE run_at END
        WHERE id = $1 AND attempt = $2 AND state = 'running'
        """,
        [
          job.id,
          job.attempt,
          if(again, do: "pending", else: "failed"),
          entry,
          backoff(job.attempt)
        ]
      )

      unless again, do: queue_next(job)
    end)

    level = if again, do: :warning, else: :error
    Logger.log(level, "job #{job.kind} #{job.id} attempt #{job.attempt} failed: #{error}")
    :ok
  end

  # As Oban does: 16 s, 31 s, 1.5 min, 4.5 min, 10.5 min… with jitter.
  defp backoff(attempt), do: attempt ** 4 + 15 + :rand.uniform(30) * attempt

  defp queue_next(job) do
    case kind!(job.kind) do
      %{every: nil} ->
        :ok

      %{every: every} ->
        at = DateTime.add(DateTime.utc_now(), every, :millisecond)
        {:ok, _} = enqueue(job.kind, %{}, key: job.kind, at: at)
    end
  end

  @doc "How long a job of this kind may run."
  def timeout(%Job{kind: kind}), do: kind!(kind).timeout

  @doc """
  Hands a running job back to the queue as if it had not started: its runner
  is stopping. Should it finish meanwhile, it runs once more.
  """
  def release(%Job{} = job) do
    DB.query!(
      """
      UPDATE jobs SET state = 'pending', attempt = attempt - 1, started_at = NULL
      WHERE id = $1 AND attempt = $2 AND state = 'running'
      """,
      [job.id, job.attempt]
    )

    :ok
  end

  @doc """
  Returns jobs lost with their runner (still running a minute past their
  kind's timeout) to the queue, or fails them after their last attempt.
  """
  def rescue_orphans do
    now = DateTime.utc_now()

    for job <- DB.all("SELECT #{@columns} FROM jobs WHERE state = 'running'", [], Job),
        DateTime.diff(now, job.started_at, :millisecond) > timeout(job) + @lost_after_timeout,
        do: fail(job, "lost: no result past its timeout, its runner stopped")

    :ok
  end

  @doc "Deletes finished jobs older than #{@kept_days} days; returns how many."
  def prune do
    %{num_rows: deleted} =
      DB.query!(
        """
        DELETE FROM jobs WHERE state IN ('done', 'failed', 'cancelled')
          AND finished_at < now() - make_interval(days => $1)
        """,
        [@kept_days]
      )

    deleted
  end

  @doc false
  def nothing_about(_scope, _done), do: %{}

  @doc "The visible kinds as the workspace sees them (`status/2`), by name."
  def overview(%Scope{} = scope) do
    for name <- names(), kind!(name).visible, do: status(scope, name)
  end

  @doc """
  Queues a run of a visible kind asked for by a member, unless the workspace
  asked for one in the last #{@request_every_minutes} minutes; a run already
  waiting is not doubled. Returns the kind's `status/2`.
  """
  def request(%Scope{} = scope, name) do
    with %{visible: true} <- Map.merge(@defaults, Map.get(kinds(), name, %{})),
         nil <- requested_until(scope, name) do
      args = %{"workspace_id" => scope.workspace_id, "requested_by" => scope.user_id}
      {:ok, _} = enqueue(name, args, key: "#{name}:#{scope.workspace_id}")
      {:ok, status(scope, name)}
    else
      %DateTime{} = until ->
        {:error, {:rate_limited, max(DateTime.diff(until, DateTime.utc_now()), 1)}}

      _ ->
        {:error, :not_found}
    end
  end

  defp requested_until(scope, name) do
    DB.one(
      """
      SELECT max(inserted_at) + make_interval(mins => $3) AS until FROM jobs
      WHERE kind = $1 AND args->>'workspace_id' = $2 AND args ? 'requested_by'
        AND inserted_at > now() - make_interval(mins => $3)
      """,
      [name, scope.workspace_id, @request_every_minutes]
    ).until
  end

  @doc """
  A visible kind for the workspace: its last finished run (when, and whether
  it failed, with the retry if one is coming), whether a run is going on
  or waiting to start, the next planned run, until when a request must
  wait, and what the kind says about its last good run (`about`). A scoped
  kind counts the planned runs and this workspace's own.
  """
  def status(%Scope{} = scope, name) do
    kind = kind!(name)

    relevant =
      "kind = $1 AND (NOT $3 OR args->>'workspace_id' IS NULL OR args->>'workspace_id' = $2)"

    args = [name, scope.workspace_id, kind.scoped]

    last =
      DB.one(
        """
        SELECT #{@columns} FROM jobs
        WHERE #{relevant} AND finished_at IS NOT NULL AND state <> 'cancelled'
        ORDER BY finished_at DESC LIMIT 1
        """,
        args,
        Job
      )

    done =
      if last && last.state == "done",
        do: last,
        else:
          DB.one(
            "SELECT #{@columns} FROM jobs WHERE #{relevant} AND state = 'done' ORDER BY finished_at DESC LIMIT 1",
            args,
            Job
          )

    %{running: running} =
      DB.one(
        """
        SELECT EXISTS (SELECT 1 FROM jobs WHERE #{relevant}
          AND (state = 'running' OR (state = 'pending' AND run_at <= now()))) AS running
        """,
        args
      )

    next = DB.one("SELECT run_at FROM jobs WHERE key = $1 AND state = 'pending'", [name])

    %{
      kind: name,
      last_run_at: last && last.finished_at,
      failed: last != nil and last.state != "done",
      retry_at: if(last && last.state == "pending", do: last.run_at),
      running: running,
      next_run_at: next && next.run_at,
      requestable_at: requested_until(scope, name),
      about: kind.about.(scope, done)
    }
  end

  # Wakes the runner; inside a transaction, only once it commits.
  defp notify, do: DB.query!("SELECT pg_notify($1, '')", [@channel])

  @doc false
  def channel, do: @channel
end
