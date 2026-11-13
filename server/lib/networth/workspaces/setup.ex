defmodule Networth.Workspaces.Setup do
  @moduledoc """
  What a new workspace starts with, made in the transaction that makes it:
  one's own accounts with their balances. Each is made by `Accounts.create/2`,
  as if added by hand; an invalid one rolls the whole workspace back, and its
  error names it: `"accounts.1.name"`.

      "accounts" => [%{"type", "name", "currency", "opening_balance"}]
  """

  alias Networth.{Accounts, Params, Scope}

  @max 50

  def run(%Scope{} = scope, params) do
    with {:ok, items} <- list(params, "accounts"),
         :ok <- distinct(items, "accounts"),
         {:ok, _} <- each(items, "accounts", &account(scope, &1)) do
      :ok
    end
  end

  defp list(params, key) do
    case Map.get(params, key) do
      nil ->
        {:ok, []}

      items when is_list(items) and length(items) > @max ->
        Params.invalid(key, :invalid_count, %{min: 0, max: @max})

      items when is_list(items) ->
        if Enum.all?(items, &is_map/1), do: {:ok, items}, else: Params.invalid(key, :not_list)

      _ ->
        Params.invalid(key, :not_list)
    end
  end

  # Two accounts of one name: told on the second before anything is made (a
  # refused insert would roll the whole transaction back, the path lost).
  defp distinct(items, key) do
    names = Enum.map(items, &(is_binary(&1["name"]) && String.downcase(String.trim(&1["name"]))))

    case Enum.find(Enum.with_index(names), fn {n, i} -> n && n in Enum.take(names, i) end) do
      nil -> :ok
      {_, i} -> Params.invalid("#{key}.#{i}.name", :duplicate)
    end
  end

  # Makes the items in order and stops at the first that fails: after a
  # refused write the transaction takes no more queries.
  defp each(items, key, fun) do
    items
    |> Enum.with_index()
    |> Enum.reduce_while({:ok, []}, fn {item, i}, {:ok, made} ->
      case fun.(item) do
        {:ok, value} -> {:cont, {:ok, made ++ [value]}}
        {:error, {:invalid, errors}} -> {:halt, {:error, {:invalid, prefix(errors, key, i)}}}
        error -> {:halt, error}
      end
    end)
  end

  defp prefix(errors, key, i),
    do: Map.new(errors, fn {field, e} -> {"#{key}.#{i}.#{field}", e} end)

  defp account(scope, item) do
    own = Accounts.types() -- ["person"]

    with {:ok, _} <- Params.one_of(item, "type", own, required: true) do
      Accounts.create(scope, Map.take(item, ~w(type name currency opening_balance)))
    end
  end
end
