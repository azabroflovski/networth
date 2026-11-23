defmodule Networth.Ledger.BalanceTest do
  use Networth.DataCase

  setup :ledger_setup

  defp set_balance(scope, account, params) do
    Ledger.set_balance(scope, account.id, params)
  end

  describe "set_balance/3" do
    test "posts the difference today so the balance is the real one", %{
      scope: scope,
      cash: cash
    } do
      assert {:ok, %{transaction: adjustment, account: account}} =
               set_balance(scope, cash, %{"balance" => "999900.50", "note" => "Lost somewhere"})

      assert adjustment.type == "adjustment"
      assert adjustment.description == "Lost somewhere"
      assert adjustment.occurred_on == Networth.Workspaces.today(scope)

      assert [%{account_id: id, amount: -9_950}, %{account_type: "adjustment", amount: 9_950}] =
               adjustment.entries

      assert id == cash.id
      assert account.balance == 99_990_050
      assert ledger_totals(scope) == [%{currency: "USD", total: 0}, %{currency: "UZS", total: 0}]
    end

    test "the same balance posts nothing", %{scope: scope, cash: cash} do
      assert {:ok, %{transaction: nil, account: %{balance: 100_000_000}}} =
               set_balance(scope, cash, %{"balance" => "1000000"})

      {:ok, _} = set_balance(scope, cash, %{"balance" => "1000100"})
      assert {:ok, %{transaction: nil}} = set_balance(scope, cash, %{"balance" => "1000100"})
      assert {:ok, %{transactions: [_]}} = Ledger.list(scope, %{"type" => "adjustment"})
    end

    test "a difference the user can name is an expense or income", %{scope: scope, cash: cash} do
      groceries = category_id(scope, "Groceries")
      salary = category_id(scope, "Salary")

      assert {:ok, %{transaction: %{type: "expense"} = expense}} =
               set_balance(scope, cash, %{"balance" => "999000", "category_id" => groceries})

      assert expense.entries |> Enum.find(&(&1.account_id == cash.id)) |> Map.get(:amount) ==
               -100_000

      assert {:ok, %{transaction: %{type: "income"}}} =
               set_balance(scope, cash, %{"balance" => "999500", "category_id" => salary})

      assert balance(scope, cash.id) == 99_950_000

      assert {:error, {:invalid, %{"category_id" => %{code: :wrong_kind}}}} =
               set_balance(scope, cash, %{"balance" => "1", "category_id" => salary})

      assert balance(scope, cash.id) == 99_950_000
    end

    test "a liability is set to the amount owed", %{scope: scope} do
      credit =
        account!(scope, %{
          "type" => "credit_card",
          "currency" => "UZS",
          "opening_balance" => "300"
        })

      {:ok, _} = set_balance(scope, credit, %{"balance" => "320"})
      assert balance(scope, credit.id) == 32_000

      # More owed is money spent.
      {:ok, %{transaction: %{type: "expense"}}} =
        set_balance(scope, credit, %{
          "balance" => "330",
          "category_id" => category_id(scope, "Groceries")
        })

      assert balance(scope, credit.id) == 33_000
    end

    test "the new balance is the one the account shows, later operations in", %{
      scope: scope,
      card: card
    } do
      post!(scope, %{
        "type" => "income",
        "account_id" => card.id,
        "amount" => "5",
        "occurred_on" => Date.to_iso8601(Date.add(Networth.Workspaces.today(scope), 3))
      })

      {:ok, %{transaction: adjustment}} = set_balance(scope, card, %{"balance" => "10"})

      assert adjustment.occurred_on == Networth.Workspaces.today(scope)
      assert Enum.find(adjustment.entries, &(&1.account_id == card.id)).amount == 500
      assert balance(scope, card.id) == 1_000
    end

    test "corrections stay out of income and expense", %{scope: scope, card: card} do
      {:ok, _} = set_balance(scope, card, %{"balance" => "5"})
      today = Date.to_iso8601(Networth.Workspaces.today(scope))

      assert {:ok, %{currencies: [%{income: %{total: 0}, expense: %{total: 0}} = uzs]}} =
               Networth.Reports.income_expense(scope, %{"from" => today, "to" => today})

      assert uzs.adjustments == 500

      assert {:ok, %{inflow: 0, outflow: 0, adjusted: 500, closing_balance: 500}} =
               Networth.Reports.account_activity(scope, card.id, %{"from" => today, "to" => today})
    end

    test "concurrent requests for the same balance post once", %{scope: scope, cash: cash} do
      1..5
      |> Enum.map(fn _ ->
        Task.async(fn -> set_balance(scope, cash, %{"balance" => "123"}) end)
      end)
      |> Enum.each(&Task.await/1)

      assert balance(scope, cash.id) == 12_300
      assert {:ok, %{transactions: [_]}} = Ledger.list(scope, %{"type" => "adjustment"})
    end

    test "validates input", %{scope: scope, cash: cash, usd: usd} do
      %{scope: other} = register!()

      assert {:error, {:invalid, %{"balance" => _}}} = set_balance(scope, cash, %{})

      assert {:error, {:invalid, %{"balance" => _}}} =
               set_balance(scope, usd, %{"balance" => "1.001"})

      assert {:error, {:invalid, %{"note" => _}}} =
               set_balance(scope, cash, %{"balance" => "1", "note" => String.duplicate("x", 501)})

      assert set_balance(other, cash, %{"balance" => "1"}) == {:error, :not_found}

      {:ok, _} = Accounts.update(scope, cash.id, %{"archived" => true})

      assert {:error, {:invalid, %{"account_id" => _}}} =
               set_balance(scope, cash, %{"balance" => "1"})
    end
  end
end
