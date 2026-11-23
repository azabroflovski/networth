defmodule Networth.Accounts.RemovalTest do
  use Networth.DataCase

  setup :ledger_setup

  test "an account with nothing but its opening balance is deleted with it", %{scope: scope} do
    account = account!(scope, %{"currency" => "UZS", "opening_balance" => "1000"})
    {:ok, %{transactions: [opening]}} = Ledger.list(scope, %{"account_id" => account.id})

    assert {:ok, nil} = Accounts.delete(scope, account.id)
    assert {:error, :not_found} = Accounts.get(scope, account.id)
    assert {:error, :not_found} = Ledger.get(scope, opening.id)
  end

  test "an account with transactions or a recurring payment is kept", %{scope: scope} do
    used = account!(scope, %{"currency" => "UZS", "opening_balance" => "1000"})
    post!(scope, %{"type" => "expense", "account_id" => used.id, "amount" => "5"})
    assert {:error, :account_in_use} = Accounts.delete(scope, used.id)
    assert {:ok, _} = Accounts.get(scope, used.id)
    assert {:ok, %{transactions: [_, _]}} = Ledger.list(scope, %{"account_id" => used.id})

    planned = account!(scope, %{"currency" => "UZS"})

    {:ok, _} =
      Networth.Recurring.create(scope, %{
        "type" => "expense",
        "account_id" => planned.id,
        "amount" => "10",
        "unit" => "month",
        "every" => 1,
        "anchor_on" => "2026-11-01"
      })

    assert {:error, :account_in_use} = Accounts.delete(scope, planned.id)
  end

  test "the database itself refuses to drop an account with entries", %{scope: scope} do
    account = account!(scope, %{"currency" => "UZS", "opening_balance" => "1000"})

    assert_raise Postgrex.Error, ~r/foreign key/, fn ->
      Networth.DB.query!("DELETE FROM accounts WHERE id = $1", [account.id])
    end
  end

  defp give(scope, from, to, amount) do
    post!(scope, %{
      "type" => "transfer",
      "from_account_id" => from.id,
      "to_account_id" => to.id,
      "amount" => amount
    })
  end

  defp monthly(scope, attrs) do
    {:ok, template} =
      Networth.Recurring.create(
        scope,
        Map.merge(
          %{"amount" => "10", "unit" => "month", "every" => 1, "anchor_on" => "2026-11-01"},
          attrs
        )
      )

    template
  end

  describe "moving the transactions" do
    test "they land on the other account; its balance takes the removed one's",
         %{scope: scope, cash: cash, card: card} do
      old = account!(scope, %{"currency" => "UZS", "type" => "card", "opening_balance" => "5000"})
      spent = post!(scope, %{"type" => "expense", "account_id" => old.id, "amount" => "300"})
      give(scope, old, cash, "200")
      between = give(scope, card, old, "100")
      rent = monthly(scope, %{"type" => "expense", "account_id" => old.id})

      collapsing =
        monthly(scope, %{"type" => "transfer", "account_id" => card.id, "to_account_id" => old.id})

      cash_before = balance(scope, cash.id)
      card_before = balance(scope, card.id)
      old_before = balance(scope, old.id)

      assert {:ok, %{between: 1, can_receive: true}} =
               Accounts.removal(scope, old.id, %{"to_account_id" => card.id})

      assert {:ok, nil} =
               Accounts.delete(scope, old.id, %{
                 "transactions" => "move",
                 "to_account_id" => card.id
               })

      # The card holds both accounts' money; the 100 that went between them
      # is gone from both sides at once.
      assert balance(scope, card.id) == card_before + old_before

      assert balance(scope, cash.id) == cash_before
      assert {:ok, moved} = Ledger.get(scope, spent.id)
      assert Enum.any?(moved.entries, &(&1.account_id == card.id))
      assert moved.version == 2
      assert {:error, :not_found} = Ledger.get(scope, between.id)
      assert {:ok, %{account_id: card_id}} = Networth.Recurring.get(scope, rent.id)
      assert card_id == card.id
      assert {:error, :not_found} = Networth.Recurring.get(scope, collapsing.id)
      assert {:error, :not_found} = Accounts.get(scope, old.id)

      {:ok, %{events: [deleted | _]}} = Networth.Activity.list(scope)

      assert %{action: "account.deleted", data: %{"transactions" => "moved", "count" => 3}} =
               deleted

      assert deleted.data["to_account_id"] == card.id
    end

    test "only to an active account of the same currency and kind, not a person's",
         %{scope: scope, cash: cash, usd: usd} do
      old = account!(scope, %{"currency" => "UZS", "opening_balance" => "10"})
      post!(scope, %{"type" => "expense", "account_id" => old.id, "amount" => "1"})
      credit = account!(scope, %{"currency" => "UZS", "type" => "credit_card"})
      person = person_account!(scope, "UZS")

      {:ok, archived} =
        Accounts.update(scope, account!(scope, %{"currency" => "UZS"}).id, %{"archived" => true})

      for to <- [usd, credit, person, archived, old] do
        assert {:error, {:invalid, %{"to_account_id" => %{code: :cannot_receive}}}} =
                 Accounts.delete(scope, old.id, %{
                   "transactions" => "move",
                   "to_account_id" => to.id
                 })
      end

      assert {:ok, %{can_receive: false}} =
               Accounts.removal(scope, old.id, %{"to_account_id" => usd.id})

      assert {:ok, %{can_receive: true}} =
               Accounts.removal(scope, old.id, %{"to_account_id" => cash.id})

      assert {:ok, _} = Accounts.get(scope, old.id)
    end
  end

  describe "deleting the transactions" do
    test "the name confirms it; the other accounts lose what those transactions gave them",
         %{scope: scope, cash: cash} do
      old =
        account!(scope, %{"name" => "Old card", "currency" => "UZS", "opening_balance" => "5000"})

      give(scope, old, cash, "200")
      monthly(scope, %{"type" => "expense", "account_id" => old.id})
      cash_before = balance(scope, cash.id)

      assert {:ok, %{empty: false, transactions: 2, recurring: 1, affected: [cash_change]}} =
               Accounts.removal(scope, old.id, %{})

      assert %{name: "Cash UZS", change: "-200.00"} = cash_change

      assert {:error, :account_in_use} = Accounts.delete(scope, old.id, %{})

      assert {:error, {:invalid, %{"confirm" => %{code: :name_mismatch}}}} =
               Accounts.delete(scope, old.id, %{
                 "transactions" => "delete",
                 "confirm" => "old card"
               })

      assert {:ok, nil} =
               Accounts.delete(scope, old.id, %{
                 "transactions" => "delete",
                 "confirm" => "Old card"
               })

      assert balance(scope, cash.id) == cash_before - 200_00
      assert {:ok, []} = {:ok, Networth.Recurring.of_account(scope, old.id)}
      assert {:ok, %{transactions: []}} = Ledger.list(scope, %{"account_id" => old.id})
    end
  end
end
