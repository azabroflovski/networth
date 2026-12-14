defmodule Networth.Release do
  @moduledoc """
  Tasks for a built release, where Mix is not available:

      bin/networth eval "Networth.Release.migrate()"
      bin/networth eval 'Networth.Release.run_job("recurring.post")'
      bin/networth eval "Networth.Release.seed()"
  """

  def migrate do
    Application.load(:networth)
    {:ok, _} = Application.ensure_all_started(:postgrex)
    Networth.DB.Migrator.migrate()
  end

  @doc "Fills the database with the demo data of `mix db.seed` (priv/seeds.exs); safe to run again."
  def seed do
    start_core()
    Code.eval_file(Application.app_dir(:networth, "priv/seeds.exs"))
    :ok
  end

  @doc "Runs a background job now (`Networth.Jobs.run/2`) and prints how it ended."
  def run_job(kind, args \\ %{}) do
    start_core()
    kind |> Networth.Jobs.run(args) |> Networth.Jobs.describe() |> IO.puts()
  end

  # The app without the HTTP server and the jobs runner: the database is enough.
  defp start_core do
    Application.load(:networth)
    Application.put_env(:networth, :server, false)
    Application.put_env(:networth, :jobs_runner, false)
    {:ok, _} = Application.ensure_all_started(:networth)
  end
end
