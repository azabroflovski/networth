defmodule Networth.Ledger.Batch do
  @moduledoc """
  Posting several operations at once: all of them or none. Every item is
  validated before anything is written, so the client gets the errors of all
  items in one response, prefixed with the item index (`transactions.2.amount`).
  """

  alias Networth.{DB, Params, Scope, Tags}
  alias Networth.Ledger.Posting

  @max_items 100

  def create_many(%Scope{} = scope, params) do
    with {:ok, items} <- items(params) do
      case DB.transaction(fn -> post_all(scope, items) end) do
        # A concurrent retry of the same batch wrote first: run again, the
        # written items are then replayed by their idempotency keys.
        {:error, reason} when reason in [:duplicate, :id_taken] ->
          DB.transaction(fn -> post_all(scope, items) end)

        result ->
          result
      end
    end
  end

  defp items(params) do
    case Map.get(params, "transactions") do
      list when is_list(list) and list != [] and length(list) <= @max_items ->
        cond do
          not Enum.all?(list, &is_map/1) ->
            Params.invalid("transactions", :not_list)

          (repeats = repeats(list, "idempotency_key") ++ repeats(list, "id")) != [] ->
            invalid(repeats)

          true ->
            {:ok, list}
        end

      _ ->
        Params.invalid("transactions", :invalid_count, %{min: 1, max: @max_items})
    end
  end

  # Two items of a batch with one key or id would collide with each other.
  defp repeats(items, field) do
    items
    |> Enum.with_index()
    |> Enum.filter(fn {item, _} -> is_binary(item[field]) end)
    |> Enum.group_by(fn {item, _} -> item[field] end, &elem(&1, 1))
    |> Enum.flat_map(fn {_, [_ | repeats]} -> Enum.map(repeats, &"#{&1}.#{field}") end)
  end

  defp invalid(fields),
    do: {:error, {:invalid, Map.new(fields, &{"transactions.#{&1}", %{code: :duplicate}})}}

  defp post_all(scope, items) do
    checked =
      items |> Enum.with_index() |> Enum.map(fn {item, i} -> {i, check(scope, item, i)} end)

    with {:ok, by_index} <- Params.all(checked) do
      by_index
      |> Enum.sort()
      |> Enum.map(fn
        {_, {:existing, transaction}} -> transaction
        {_, {:new, attrs}} -> Posting.insert(scope, attrs)
      end)
    else
      {:error, reason} -> DB.rollback(reason)
    end
  end

  defp check(scope, item, i) do
    with {:ok, %{type: type, attrs: attrs}} <-
           Params.all(
             type: Params.one_of(item, "type", Posting.postable_types(), required: true),
             attrs: Posting.common_attrs(scope, item)
           ),
         {:new, attrs} <- existing(scope, attrs),
         {:ok, posting} <- Posting.build(type, scope, item),
         :ok <- Tags.validate_ids(scope, attrs.tag_ids) do
      {:ok, {:new, Map.merge(attrs, posting)}}
    else
      {:existing, transaction} -> {:ok, {:existing, transaction}}
      {:error, {:invalid, errors}} -> {:error, {:invalid, prefix(errors, i)}}
      {:error, reason} -> DB.rollback(reason)
    end
  end

  defp existing(scope, attrs) do
    case Posting.replay(scope, attrs) do
      nil -> {:new, attrs}
      {:ok, transaction} -> {:existing, transaction}
      error -> error
    end
  end

  defp prefix(errors, i), do: Map.new(errors, fn {k, v} -> {"transactions.#{i}.#{k}", v} end)
end
