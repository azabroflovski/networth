defmodule Mix.Tasks.Jobs.Run do
  @shortdoc "Runs a background job now"
  @moduledoc """
  Runs a job here, through the queue (`Networth.Jobs.run/2`), and prints how
  it ended:

      mix jobs.run recurring.post
      mix jobs.run workspace.purge '{"workspace_id": "…"}'
  """
  use Mix.Task

  alias Networth.Jobs

  @impl true
  def run([kind | rest]) when length(rest) <= 1 do
    unless kind in Jobs.names(),
      do: Mix.raise("Unknown kind #{kind}; known: #{Enum.join(Jobs.names(), ", ")}")

    # The app, for what jobs use (the database, HTTP), without the HTTP
    # server or a runner of its own.
    Mix.Task.run("app.config")
    Application.put_env(:networth, :server, false)
    Application.put_env(:networth, :jobs_runner, false)
    Mix.Task.run("app.start")
    args = with [json] <- rest, do: Jason.decode!(json), else: (_ -> %{})
    kind |> Jobs.run(args) |> Jobs.describe() |> Mix.shell().info()
  end

  def run(_), do: Mix.raise("Usage: mix jobs.run KIND [JSON_ARGS]")
end
