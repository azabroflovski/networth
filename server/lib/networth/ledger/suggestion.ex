defmodule Networth.Ledger.Suggestion do
  @moduledoc """
  What an expense or income about to be recorded is likely to be, learnt from
  the operations already recorded: its kind, category and the accounts it is
  likely paid from, most likely first. Nothing is stored: the history itself
  is what is learnt from, so a changed habit shows in the next suggestion.
  """

  alias Networth.{DB, Params, Scope}

  # How many recent operations each signal looks at: recent enough to follow
  # a changed habit, many enough that one exception does not decide.
  @window 20

  @doc """
  Params: `description` (required), optional `type` (expense or income, when
  the caller already knows) and `category_id`. What the latest operation
  with this description was (its description as written, type, largest
  category) comes back when there is one, and then overrides the given type
  and category. The accounts come from three
  signals, each one's accounts after the stronger one's: the operations with
  this description (`"description"`), those in the category (`"category"`),
  and what the member recording has used for this kind (`"habit"`). Only open
  own accounts are suggested.
  """
  def suggest(%Scope{} = scope, params) do
    with {:ok, p} <-
           Params.all(
             description: Params.string(params, "description", required: true, max: 500),
             type: Params.one_of(params, "type", ~w(expense income)),
             category_id: Params.id(params, "category_id")
           ) do
      last = last_written(scope, p.description)
      type = (last && last.type) || p.type || "expense"
      category_id = (last && last.category_id) || p.category_id

      accounts =
        [
          {"description", by_description(scope, p.description)},
          {"category", category_id && by_category(scope, category_id)},
          {"habit", by_member(scope, type)}
        ]
        |> Enum.flat_map(fn {reason, ids} -> Enum.map(ids || [], &{&1, reason}) end)
        |> Enum.uniq_by(&elem(&1, 0))
        |> Enum.map(fn {id, reason} -> %{account_id: id, reason: reason} end)

      {:ok,
       %{
         description: last && last.description,
         type: last && last.type,
         category_id: last && last.category_id,
         accounts: accounts
       }}
    end
  end

  @same_description "casefold(t.description COLLATE pg_unicode_fast) = casefold($2 COLLATE pg_unicode_fast)"

  # The latest expense or income written the same way, as it was written.
  defp last_written(scope, description) do
    DB.one(
      """
      SELECT t.description, t.type,
        (SELECT e.category_id FROM ledger_entries e WHERE e.transaction_id = t.id
          AND e.category_id IS NOT NULL ORDER BY abs(e.amount) DESC, e.id LIMIT 1) AS category_id
      FROM transactions t
      WHERE t.workspace_id = $1 AND t.type IN ('expense', 'income') AND #{@same_description}
      ORDER BY t.occurred_on DESC, t.id DESC LIMIT 1
      """,
      [scope.workspace_id, description]
    )
  end

  defp by_description(scope, description),
    do: ranked(scope, @same_description, [description])

  defp by_category(scope, category_id) do
    ranked(
      scope,
      "EXISTS (SELECT 1 FROM ledger_entries c WHERE c.transaction_id = t.id AND c.category_id = $2)",
      [category_id]
    )
  end

  defp by_member(scope, type),
    do: ranked(scope, "t.created_by = $2 AND t.type = $3", [scope.user_id, type])

  # Open own accounts of the latest matching expenses and incomes, the most
  # used among them first, then the most recently used.
  defp ranked(scope, condition, args) do
    DB.all(
      """
      WITH recent AS (
        SELECT t.id, t.occurred_on FROM transactions t
        WHERE t.workspace_id = $1 AND t.type IN ('expense', 'income') AND #{condition}
        ORDER BY t.occurred_on DESC, t.id DESC LIMIT #{@window}
      )
      SELECT e.account_id FROM recent r
      JOIN ledger_entries e ON e.transaction_id = r.id
      JOIN accounts a ON a.id = e.account_id
      WHERE NOT a.system AND a.type <> 'person' AND a.archived_at IS NULL
      GROUP BY e.account_id
      ORDER BY count(DISTINCT r.id) DESC, max(r.occurred_on) DESC, e.account_id
      """,
      [scope.workspace_id | args]
    )
    |> Enum.map(& &1.account_id)
  end
end
