defmodule Networth.Jobs.Runner do
  @moduledoc """
  Runs queued jobs (`Networth.Jobs`): up to `@slots` at a time, each in its
  own process under `Networth.Jobs.Tasks` and killed after its kind's
  timeout. It looks for work when a job is queued (`NOTIFY` after the
  commit), when a job ends and every few seconds anyway; once a minute it
  returns lost jobs to the queue and queues the periodic kinds that have no
  run queued. Stopping with the application, it hands its running jobs
  back at once. Several runners (servers) share the queue safely.
  """

  use GenServer

  alias Networth.{DB, Jobs}

  require Logger

  @slots 5
  @poll :timer.seconds(5)
  @tick :timer.minutes(1)

  def start_link(_opts), do: GenServer.start_link(__MODULE__, nil, name: __MODULE__)

  @impl true
  def init(nil) do
    Process.flag(:trap_exit, true)

    {:ok, listener} =
      Postgrex.Notifications.start_link(DB.connection_opts() ++ [auto_reconnect: true])

    Postgrex.Notifications.listen(listener, Jobs.channel())
    send(self(), :tick)
    Process.send_after(self(), :poll, @poll)
    {:ok, %{running: %{}}}
  end

  @impl true
  def handle_info(:tick, state) do
    safely(fn ->
      Jobs.rescue_orphans()
      Jobs.schedule_periodic()
    end)

    Process.send_after(self(), :tick, @tick)
    {:noreply, dispatch(state)}
  end

  def handle_info(:poll, state) do
    Process.send_after(self(), :poll, @poll)
    {:noreply, dispatch(state)}
  end

  def handle_info({:notification, _listener, _ref, _channel, _payload}, state),
    do: {:noreply, dispatch(state)}

  # A job ended; it recorded how it went itself.
  def handle_info({ref, _result}, %{running: running} = state) when is_map_key(running, ref) do
    Process.demonitor(ref, [:flush])
    {:noreply, state |> finish(ref) |> dispatch()}
  end

  # A job's process died before recording anything.
  def handle_info({:DOWN, ref, :process, _pid, reason}, %{running: running} = state)
      when is_map_key(running, ref) do
    {_task, job, _timer} = running[ref]
    safely(fn -> Jobs.fail(job, "crashed: #{Exception.format_exit(reason)}") end)
    {:noreply, state |> finish(ref) |> dispatch()}
  end

  def handle_info({:timeout, ref}, %{running: running} = state) when is_map_key(running, ref) do
    {task, job, _timer} = running[ref]
    Task.shutdown(task, :brutal_kill)
    safely(fn -> Jobs.fail(job, "timed out after #{div(Jobs.timeout(job), 1000)} s") end)
    {:noreply, state |> finish(ref) |> dispatch()}
  end

  # The listener is linked: without it the runner restarts with a new one.
  def handle_info({:EXIT, _pid, reason}, state), do: {:stop, reason, state}

  def handle_info(_message, state), do: {:noreply, state}

  @impl true
  def terminate(_reason, %{running: running}) do
    for {_ref, {_task, job, _timer}} <- running, do: safely(fn -> Jobs.release(job) end)
  end

  defp finish(state, ref) do
    {{_task, _job, timer}, running} = Map.pop(state.running, ref)
    Process.cancel_timer(timer)
    %{state | running: running}
  end

  defp dispatch(%{running: running} = state) do
    free = @slots - map_size(running)
    jobs = if free > 0, do: safely(fn -> Jobs.claim(free) end, []), else: []
    Enum.reduce(jobs, state, &start/2)
  end

  defp start(job, state) do
    task = Task.Supervisor.async_nolink(Networth.Jobs.Tasks, fn -> Jobs.execute(job) end)
    timer = Process.send_after(self(), {:timeout, task.ref}, Jobs.timeout(job))
    put_in(state.running[task.ref], {task, job, timer})
  end

  # The database being away must not take the runner down with it: the
  # next poll tries again, and a lost job comes back as an orphan.
  defp safely(fun, fallback \\ :ok) do
    fun.()
  rescue
    error ->
      Logger.error("jobs: #{Exception.message(error)}")
      fallback
  end
end
