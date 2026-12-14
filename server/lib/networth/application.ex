defmodule Networth.Application do
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children =
      [Networth.DB, Networth.RateLimit, {Task.Supervisor, name: Networth.Jobs.Tasks}] ++
        jobs_runner() ++ http_server()

    Supervisor.start_link(children, strategy: :one_for_one, name: Networth.Supervisor)
  end

  # Tests run jobs themselves (`Networth.Jobs.drain/0`).
  defp jobs_runner do
    if Application.get_env(:networth, :jobs_runner, false), do: [Networth.Jobs.Runner], else: []
  end

  defp http_server do
    if Application.get_env(:networth, :server, false) do
      [
        {Bandit,
         plug: Networth.Web.Router,
         ip: Application.fetch_env!(:networth, :ip),
         port: Application.fetch_env!(:networth, :port)}
      ]
    else
      []
    end
  end
end
