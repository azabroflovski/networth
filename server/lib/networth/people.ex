defmodule Networth.People do
  @moduledoc """
  People of a workspace. What is owed with a person, either way, is their
  person account, one per currency; the accounts carry the person's name,
  which the database keeps in sync on rename.
  """

  alias Networth.{Activity, DB, Params, Scope}
  alias Networth.People.Person

  def list(%Scope{} = scope) do
    DB.all(
      "SELECT * FROM people WHERE workspace_id = $1 ORDER BY casefold(name COLLATE pg_unicode_fast)",
      [scope.workspace_id],
      Person
    )
  end

  def get(%Scope{} = scope, id) do
    with id when is_binary(id) <- Params.cast_id(id),
         %{} = person <-
           DB.one(
             "SELECT * FROM people WHERE id = $1 AND workspace_id = $2",
             [id, scope.workspace_id],
             Person
           ) do
      {:ok, person}
    else
      _ -> {:error, :not_found}
    end
  end

  def create(%Scope{} = scope, params) do
    with {:ok, %{name: name, description: description}} <-
           Params.all(
             name: Params.string(params, "name", required: true),
             description: Params.string(params, "description", max: 500)
           ) do
      DB.transact(fn ->
        with {:ok, person} <-
               "INSERT INTO people (workspace_id, name, description) VALUES ($1, $2, $3) RETURNING *"
               |> DB.query([scope.workspace_id, name, description])
               |> handle_write() do
          Activity.record(scope, "person.created", "person", person.id,
            data: %{"name" => person.name}
          )

          {:ok, person}
        end
      end)
    end
  end

  @doc "Renames a person (and so their accounts) or changes the description."
  def update(%Scope{} = scope, id, params) do
    with {:ok, person} <- get(scope, id),
         {:ok, %{name: name, description: description}} <-
           Params.all(
             name: Params.string(params, "name", default: person.name),
             description:
               if(Map.has_key?(params, "description"),
                 do: Params.string(params, "description", max: 500),
                 else: {:ok, person.description}
               )
           ) do
      DB.transact(fn ->
        with {:ok, updated} <-
               "UPDATE people SET name = $3, description = $4 WHERE id = $1 AND workspace_id = $2 RETURNING *"
               |> DB.query([person.id, scope.workspace_id, name, description])
               |> handle_write() do
          changes = Activity.diff(person, updated, [:name, :description])

          if changes != %{} do
            Activity.record(scope, "person.updated", "person", person.id,
              changes: changes,
              data: %{"name" => updated.name}
            )
          end

          {:ok, updated}
        end
      end)
    end
  end

  defp handle_write({:ok, result}), do: {:ok, struct!(Person, result |> DB.to_maps() |> hd())}

  defp handle_write({:error, error}) do
    case DB.constraint_violation(error) do
      {:unique_violation, "people_name_index"} -> Params.invalid("name", :already_exists)
      _ -> raise error
    end
  end
end
