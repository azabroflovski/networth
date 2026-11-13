defmodule Networth.Ledger.BatchTest do
  use Networth.DataCase

  alias Networth.Activity

  setup :ledger_setup

  defp expense(account, amount, extra \\ %{}),
    do: Map.merge(%{"type" => "expense", "account_id" => account.id, "amount" => amount}, extra)

  test "posts every operation in order", %{scope: scope, cash: cash, card: card, usd: usd} do
    food = category_id(scope, "Groceries")

    {:ok, [taxi, groceries, transfer]} =
      Ledger.create_many(scope, %{
        "transactions" => [
          expense(cash, "120000", %{"description" => "Taxi", "occurred_on" => "2026-11-03"}),
          expense(usd, "20", %{"category_id" => food}),
          %{
            "type" => "transfer",
            "from_account_id" => cash.id,
            "to_account_id" => card.id,
            "amount" => "300000"
          }
        ]
      })

    assert {taxi.description, taxi.occurred_on} == {"Taxi", ~D[2026-11-03]}
    assert groceries.type == "expense"
    assert transfer.type == "transfer"
    assert balance(scope, cash.id) == 58_000_000
    assert balance(scope, card.id) == 30_000_000
    assert balance(scope, usd.id) == 48_000
    assert Enum.all?(ledger_totals(scope), &(&1.total == 0))

    {:ok, %{events: events}} = Activity.list(scope)
    created = for %{action: "transaction.created"} = e <- events, do: e
    assert length(created) == 5
  end

  test "an invalid item posts nothing and every error comes back", %{scope: scope, cash: cash} do
    assert {:error, {:invalid, errors}} =
             Ledger.create_many(scope, %{
               "transactions" => [
                 expense(cash, "1000"),
                 expense(cash, "-5"),
                 %{"type" => "expense", "amount" => "1"}
               ]
             })

    assert %{
             "transactions.1.amount" => %{code: :not_positive},
             "transactions.2.account_id" => %{code: :required}
           } = errors

    assert map_size(errors) == 2
    assert balance(scope, cash.id) == 100_000_000
  end

  test "the list holds 1 to 100 items", %{scope: scope, cash: cash} do
    for transactions <- [nil, [], List.duplicate(expense(cash, "1"), 101)] do
      assert {:error, {:invalid, %{"transactions" => %{code: :invalid_count}}}} =
               Ledger.create_many(scope, %{"transactions" => transactions})
    end
  end

  test "a retried batch posts nothing twice", %{scope: scope, cash: cash} do
    batch = %{
      "transactions" => [
        expense(cash, "1000", %{"idempotency_key" => "a"}),
        expense(cash, "2000", %{"idempotency_key" => "b"})
      ]
    }

    {:ok, first} = Ledger.create_many(scope, batch)
    assert {:ok, ^first} = Ledger.create_many(scope, batch)
    assert balance(scope, cash.id) == 99_700_000

    changed = put_in(batch, ["transactions", Access.at(1), "amount"], "3000")
    assert {:error, :idempotency_key_reused} = Ledger.create_many(scope, changed)
  end

  test "keys and ids repeated within a batch are rejected", %{scope: scope, cash: cash} do
    id = "019a0000-0000-7000-8000-000000000001"

    assert {:error, {:invalid, errors}} =
             Ledger.create_many(scope, %{
               "transactions" => [
                 expense(cash, "1", %{"idempotency_key" => "k", "id" => id}),
                 expense(cash, "2", %{"idempotency_key" => "k"}),
                 expense(cash, "3", %{"id" => id})
               ]
             })

    assert errors == %{
             "transactions.1.idempotency_key" => %{code: :duplicate},
             "transactions.2.id" => %{code: :duplicate}
           }
  end
end
