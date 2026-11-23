defmodule Mix.Tasks.Db do
  @moduledoc false

  def start do
    Mix.Task.run("app.config")
    {:ok, _} = Application.ensure_all_started(:postgrex)
  end
end

defmodule Mix.Tasks.Db.Create do
  @shortdoc "Creates the database"
  @moduledoc "Creates the database from the configured URL if it does not exist."
  use Mix.Task

  @impl true
  def run(_args) do
    Mix.Tasks.Db.start()
    Networth.DB.Migrator.create_database()
  end
end

defmodule Mix.Tasks.Db.Migrate do
  @shortdoc "Applies pending SQL migrations"
  @moduledoc "Applies pending migrations from priv/migrations."
  use Mix.Task

  @impl true
  def run(_args) do
    Mix.Tasks.Db.start()
    Networth.DB.Migrator.migrate()
  end
end

defmodule Mix.Tasks.Db.Setup do
  @shortdoc "Creates the database and applies migrations"
  @moduledoc "Creates the database if needed and applies pending migrations."
  use Mix.Task

  @impl true
  def run(_args) do
    Mix.Tasks.Db.start()
    Networth.DB.Migrator.create_database()
    Networth.DB.Migrator.migrate()
  end
end

defmodule Mix.Tasks.Db.Drop do
  @shortdoc "Drops the database"
  @moduledoc "Drops the database. Refuses to run in prod."
  use Mix.Task

  @impl true
  def run(_args) do
    if Mix.env() == :prod, do: Mix.raise("db.drop is disabled in prod")
    Mix.Tasks.Db.start()
    Networth.DB.Migrator.drop_database()
  end
end

defmodule Mix.Tasks.Db.Seed do
  @shortdoc "Fills the database with demo data"
  @moduledoc """
  Runs priv/seeds.exs: demo users and workspaces for development; then any
  priv/local/*.exs (one's own data, kept out of git). Safe to run again.
  """
  use Mix.Task

  @impl true
  def run(_args) do
    Mix.Task.run("app.config")
    # Seeding needs the database, not the HTTP server or the jobs runner.
    Application.put_env(:networth, :server, false)
    Application.put_env(:networth, :jobs_runner, false)
    Mix.Task.run("app.start")
    Code.eval_file(Application.app_dir(:networth, "priv/seeds.exs"))

    for file <- Path.wildcard(Application.app_dir(:networth, "priv/local/*.exs")) |> Enum.sort(),
        do: Code.eval_file(file)
  end
end
