defmodule Networth.Release do
  @moduledoc """
  Tasks for a built release, where Mix is not available:

      bin/networth eval "Networth.Release.migrate()"
      bin/networth eval 'Networth.Release.run_job("recurring.post")'
  """

  def migrate do
    Application.load(:networth)
    {:ok, _} = Application.ensure_all_started(:postgrex)
    Networth.DB.Migrator.migrate()
  end

  @doc "Runs a background job now (`Networth.Jobs.run/2`) and prints how it ended."
  def run_job(kind, args \\ %{}) do
    Application.load(:networth)
    Application.put_env(:networth, :server, false)
    Application.put_env(:networth, :jobs_runner, false)
    {:ok, _} = Application.ensure_all_started(:networth)
    kind |> Networth.Jobs.run(args) |> Networth.Jobs.describe() |> IO.puts()
  end
end
