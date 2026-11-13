defmodule Networth.Ledger.Debts do
  @moduledoc """
  What an operation did to a debt with a person: lent, paid back, borrowed,
  got back, wrote off, was forgiven, or an opening balance or a
  reconciliation. Whether money given is a loan or a repayment follows from
  who owed whom before it (DOMAIN «Долги»), so every debt carries the
  person's balance after the operation, in their account's natural sign:
  plus when they owe me.

  Computed when read, from the whole history of the person's account in
  date order (then insertion), so an edit of an older operation shows in
  every later one.
  """

  alias Networth.DB

  @doc "Debts of the operations by transaction id: one per person's account in it."
  def of([]), do: %{}

  def of(transactions) do
    ids = Enum.map(transactions, & &1.id)
    entries = Map.new(transactions, &{&1.id, &1.entries})

    DB.all(
      """
      WITH person_accounts AS (
        SELECT DISTINCT e.account_id FROM ledger_entries e JOIN accounts a ON a.id = e.account_id
        WHERE e.transaction_id = ANY($1) AND a.type = 'person'
      ), changes AS (
        SELECT e.account_id, e.transaction_id, sum(e.amount)::bigint AS change,
          sum(sum(e.amount)) OVER (PARTITION BY e.account_id
            ORDER BY t.occurred_on, t.inserted_at, t.id)::bigint AS balance_after
        FROM ledger_entries e JOIN transactions t ON t.id = e.transaction_id
        WHERE e.account_id IN (SELECT account_id FROM person_accounts)
        GROUP BY e.account_id, e.transaction_id, t.occurred_on, t.inserted_at, t.id
      )
      SELECT c.transaction_id, c.account_id, a.person_id, p.name AS person_name, a.currency,
        c.change, c.balance_after
      FROM changes c JOIN accounts a ON a.id = c.account_id JOIN people p ON p.id = a.person_id
      WHERE c.transaction_id = ANY($1)
      ORDER BY c.account_id
      """,
      [ids]
    )
    |> Enum.group_by(& &1.transaction_id, fn row ->
      row
      |> Map.delete(:transaction_id)
      |> Map.put(:action, action(entries[row.transaction_id], row))
    end)
  end

  @not_own ~w(person income expense opening_balance exchange adjustment)

  # Opening balances and reconciliations name themselves; an expense or income
  # on the person's account alone is a forgiven debt; any other move is money
  # given ("to", their balance grows) or got, read against the balance before.
  defp action(entries, row) do
    types = MapSet.new(entries, & &1.account_type)
    own = Enum.any?(entries, &(&1.account_type not in @not_own))

    cond do
      "opening_balance" in types -> "opening"
      "adjustment" in types -> "adjustment"
      "exchange" in types -> given_or_got(row)
      "expense" in types and not own -> "written_off"
      "income" in types and not own -> "forgiven_me"
      true -> given_or_got(row)
    end
  end

  defp given_or_got(%{change: change, balance_after: after_}) do
    before = after_ - change

    cond do
      change > 0 and before < 0 -> "repay"
      change > 0 -> "lend"
      before > 0 -> "get_back"
      true -> "borrow"
    end
  end
end
