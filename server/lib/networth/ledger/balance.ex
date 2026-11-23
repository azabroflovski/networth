defmodule Networth.Ledger.Balance do
  @moduledoc """
  Setting an account's balance, as the account shows it, to what is really
  there: the difference is posted today, as an `adjustment` or, when the
  user knows what it was, as an expense or income.
  """

  alias Networth.{Accounts, Activity, DB, Money, Params, Scope, Workspaces}
  alias Networth.Accounts.Account
  alias Networth.Ledger.Posting

  def set_balance(%Scope{} = scope, account_id, params) do
    with id when is_binary(id) <- Params.cast_id(account_id),
         {:ok, %{note: note, category_id: category_id}} <-
           Params.all(
             note: Params.string(params, "note", max: 500),
             category_id: Params.id(params, "category_id")
           ) do
      today = Workspaces.today(scope)

      DB.transaction(fn ->
        # FOR UPDATE keeps postings to this account out until we commit, so
        # the difference is computed against a stable balance.
        account =
          DB.one(
            """
            SELECT id, name, type, kind, currency, archived_at FROM accounts
            WHERE id = $1 AND workspace_id = $2 AND NOT system FOR UPDATE
            """,
            [id, scope.workspace_id],
            Account
          ) || DB.rollback(:not_found)

        if account.archived_at, do: DB.rollback({:invalid, %{"account_id" => %{code: :archived}}})

        wanted =
          case Params.amount(params, "balance", account.currency, required: true) do
            {:ok, wanted} -> wanted
            {:error, reason} -> DB.rollback(reason)
          end

        sign = Accounts.sign(account.kind)

        # The balance as the account shows it, operations dated later in: the
        # new one is what it shows afterwards.
        %{sum: sum} =
          DB.one(
            "SELECT coalesce(sum(amount), 0)::bigint AS sum FROM ledger_entries WHERE account_id = $1",
            [account.id]
          )

        transaction =
          case wanted - sign * sum do
            0 ->
              nil

            difference ->
              transaction = post(scope, account, sign * difference, today, note, category_id)

              Activity.record(scope, "account.balance_changed", "account", account.id,
                data: %{
                  "account_name" => account.name,
                  "currency" => account.currency,
                  "difference" => Money.format(difference, account.currency),
                  "transaction_id" => transaction.id
                },
                changes: %{
                  "balance" => [
                    Money.format(wanted - difference, account.currency),
                    Money.format(wanted, account.currency)
                  ]
                }
              )

              transaction
          end

        {:ok, account} = Accounts.get(scope, account.id)
        %{account: account, transaction: transaction}
      end)
    else
      {:error, _} = error -> error
      nil -> {:error, :not_found}
    end
  end

  # `debit` is what the account's entry must be. Without a category the
  # difference goes to the adjustment equity account; with one it is an
  # ordinary expense or income, which reports and budgets count.
  defp post(scope, account, debit, on, note, nil) do
    other = Accounts.system_account(scope.workspace_id, "adjustment", account.currency)

    Posting.insert(scope, %{
      type: "adjustment",
      occurred_on: on,
      description: note,
      entries: [Posting.entry(account, debit), Posting.entry(other, -debit)]
    })
  end

  defp post(scope, account, debit, on, note, category_id) do
    type = if debit > 0, do: "income", else: "expense"

    Posting.post_new(scope, type, %{occurred_on: on, description: note, tag_ids: []}, %{
      "account_id" => account.id,
      "amount" => Money.format(abs(debit), account.currency),
      "category_id" => category_id
    })
  end
end
