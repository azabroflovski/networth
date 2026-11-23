defmodule Networth.Accounts.Removal do
  @moduledoc """
  Removing an account.

  One with nothing but its opening balance and no recurring payment is an
  input mistake: it goes with its opening balance. One with history goes
  only by an explicit choice of what becomes of its transactions, `transactions`:

  - `"move"` — to `to_account_id`: another active account of the same
    currency and kind, neither a person's. Each transaction moves as a logged
    edit (`Networth.Ledger.move_to_account/4`); one between the two accounts
    would move money within one and is deleted. Recurring payments follow,
    or go when they would turn into such a move. Nothing else changes.
  - `"delete"` — the transactions and recurring payments go, each logged; the
    other accounts in them change by what they held. `confirm` must be the
    account's name.

  Without a choice an account with history is `:account_in_use`: archiving
  hides it and keeps its history. `preview/3` tells the consequences before.
  Every step goes through the same core paths as a single edit or deletion,
  in one database transaction under the account's lock.
  """

  alias Networth.{Accounts, Activity, DB, Ledger, Money, Params, Recurring, Scope}

  @doc """
  The consequences: `transactions` and `recurring` on the account, whether it
  is `empty` (removable without a choice), its `balance`; for deletion, the
  `affected` accounts with how their balances would change; with
  `to_account_id`, how many transactions are `between` the two (deleted on
  moving) and whether that account `can_receive` them.
  """
  def preview(%Scope{} = scope, id, params) do
    with {:ok, account} <- Accounts.get(scope, id),
         {:ok, to_id} <- Params.id(params, "to_account_id") do
      transactions = transactions(account.id)
      recurring = Recurring.of_account(scope, account.id)

      preview = %{
        empty: empty?(transactions, recurring),
        transactions: length(transactions),
        recurring: length(recurring),
        balance: Money.format(account.balance, account.currency),
        currency: account.currency,
        affected: affected(scope, account.id)
      }

      if to_id do
        {:ok,
         Map.merge(preview, %{
           between: Enum.count(transactions, &(to_id in &1.accounts)),
           can_receive: match?({:ok, _}, receiver(scope, account, to_id))
         })}
      else
        {:ok, preview}
      end
    end
  end

  def delete(%Scope{} = scope, id, params) do
    with {:ok, account} <- Accounts.get(scope, id),
         {:ok, choice} <-
           Params.all(
             transactions: Params.one_of(params, "transactions", ~w(move delete)),
             to_account_id: Params.id(params, "to_account_id"),
             confirm: Params.string(params, "confirm")
           ) do
      DB.transact(fn ->
        # Posting holds accounts FOR SHARE: nothing lands on them meanwhile.
        lock(account.id)
        transactions = transactions(account.id)
        recurring = Recurring.of_account(scope, account.id)

        result =
          cond do
            empty?(transactions, recurring) ->
              drop_transactions(scope, transactions, recurring)

            choice.transactions == "delete" ->
              delete_history(scope, account, choice, transactions, recurring)

            choice.transactions == "move" ->
              move_history(scope, account, choice, transactions, recurring)

            true ->
              {:error, :account_in_use}
          end

        with {:ok, how} <- result do
          DB.query!("DELETE FROM accounts WHERE id = $1", [account.id])

          Activity.record(scope, "account.deleted", "account", account.id,
            data:
              Map.merge(
                %{"name" => account.name, "type" => account.type, "currency" => account.currency},
                how
              )
          )

          {:ok, nil}
        end
      end)
    end
  end

  # The account's transactions, each with every account in it.
  defp transactions(account_id) do
    DB.all(
      """
      SELECT t.id, t.version, t.type, array_agg(DISTINCT e2.account_id) AS accounts
      FROM transactions t
      JOIN ledger_entries e ON e.transaction_id = t.id AND e.account_id = $1
      JOIN ledger_entries e2 ON e2.transaction_id = t.id
      GROUP BY t.id
      """,
      [account_id]
    )
  end

  defp empty?(transactions, recurring),
    do: recurring == [] and Enum.all?(transactions, &(&1.type == "opening_balance"))

  # How the other accounts' balances change when the account's transactions go,
  # in each account's natural sign: they lose what those transactions gave them.
  defp affected(scope, account_id) do
    DB.all(
      """
      SELECT a.id AS account_id, coalesce(a.name, p.name) AS name, a.currency, a.kind,
        sum(e.amount)::bigint AS held
      FROM ledger_entries e
      JOIN accounts a ON a.id = e.account_id
      LEFT JOIN people p ON p.id = a.person_id
      WHERE e.transaction_id IN (SELECT transaction_id FROM ledger_entries WHERE account_id = $1)
        AND e.account_id <> $1 AND NOT a.system AND a.workspace_id = $2
      GROUP BY a.id, a.name, p.name, a.currency, a.kind
      HAVING sum(e.amount) <> 0
      ORDER BY a.id
      """,
      [account_id, scope.workspace_id]
    )
    |> Enum.map(fn row ->
      %{
        account_id: row.account_id,
        name: row.name,
        currency: row.currency,
        change: Money.format(-Accounts.sign(row.kind) * row.held, row.currency)
      }
    end)
  end

  defp lock(account_id),
    do: DB.query!("SELECT 1 FROM accounts WHERE id = $1 FOR UPDATE", [account_id])

  defp drop_transactions(scope, transactions, recurring) do
    for t <- transactions, do: :ok = Ledger.delete(scope, t.id, %{"version" => t.version})
    for r <- recurring, do: {:ok, _} = Recurring.delete(scope, r.id)
    {:ok, %{}}
  end

  defp delete_history(scope, account, choice, transactions, recurring) do
    if choice.confirm == account.name do
      {:ok, _} = drop_transactions(scope, transactions, recurring)
      {:ok, %{"transactions" => "deleted", "count" => length(transactions)}}
    else
      Params.invalid("confirm", :name_mismatch)
    end
  end

  defp move_history(scope, account, choice, transactions, recurring) do
    with {:ok, to} <- receiver(scope, account, choice.to_account_id) do
      lock(to.id)

      moved =
        for t <- transactions do
          {:ok, how} = Ledger.move_to_account(scope, t.id, account.id, to.id)
          how
        end

      for r <- recurring do
        field = if r.account_id == account.id, do: "account_id", else: "to_account_id"
        other = if field == "account_id", do: r.to_account_id, else: r.account_id

        if other == to.id,
          do: {:ok, _} = Recurring.delete(scope, r.id),
          else:
            {:ok, _} = Recurring.update(scope, r.id, %{"version" => r.version, field => to.id})
      end

      {:ok,
       %{
         "transactions" => "moved",
         "to_account_id" => to.id,
         "count" => Enum.count(moved, &(&1 == :moved))
       }}
    end
  end

  # The account that takes the transactions: entries keep their currency and
  # kind, a person's debts stay with the person.
  defp receiver(scope, account, to_id) do
    with :ok <- if(to_id, do: :ok, else: Params.invalid("to_account_id", :required)),
         {:ok, to} <- found(scope, to_id),
         true <-
           to.id != account.id and to.currency == account.currency and to.kind == account.kind and
             is_nil(to.archived_at) and is_nil(to.person_id) and is_nil(account.person_id) do
      {:ok, to}
    else
      false -> Params.invalid("to_account_id", :cannot_receive)
      error -> error
    end
  end

  defp found(scope, id) do
    case Accounts.get(scope, id) do
      {:ok, account} -> {:ok, account}
      {:error, :not_found} -> Params.invalid("to_account_id", :not_found)
    end
  end
end
