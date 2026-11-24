defmodule Networth.RecurringTest do
  use Networth.DataCase

  alias Networth.Recurring

  setup :ledger_setup

  defp netflix!(scope, account, attrs \\ %{}) do
    {:ok, template} =
      Recurring.create(
        scope,
        Map.merge(
          %{
            "type" => "expense",
            "account_id" => account.id,
            "amount" => "120000",
            "description" => "Netflix",
            "anchor_on" => "2026-01-31"
          },
          attrs
        )
      )

    template
  end

  defp due_on(scope, to) do
    {:ok, due} = Recurring.due(scope, %{"to" => to})
    Enum.map(due, &Date.to_iso8601(&1.due_on))
  end

  test "a template's category is taken off with nil", %{scope: scope, card: card} do
    groceries = category_id(scope, "Groceries")
    template = netflix!(scope, card, %{"category_id" => groceries})
    assert template.category_id == groceries

    assert {:ok, %{category_id: nil}} =
             Recurring.update(scope, template.id, %{
               "version" => template.version,
               "category_id" => nil
             })
  end

  describe "schedule" do
    test "a monthly date keeps its day where the month has it", %{scope: scope, card: card} do
      template = netflix!(scope, card)

      assert Enum.map(0..3, &Recurring.date_at(template, &1)) ==
               [~D[2026-01-31], ~D[2026-02-28], ~D[2026-03-31], ~D[2026-04-30]]
    end

    test "weeks and years step from the anchor", %{scope: scope, card: card} do
      weekly = netflix!(scope, card, %{"unit" => "week", "every" => 2})
      assert Recurring.date_at(weekly, 2) == ~D[2026-02-28]

      leap = netflix!(scope, card, %{"unit" => "year", "anchor_on" => "2028-02-29"})
      assert Recurring.date_at(leap, 1) == ~D[2029-02-28]
    end

    test "due dates run from the anchor up to the date asked", %{scope: scope, card: card} do
      netflix!(scope, card)
      assert due_on(scope, "2026-03-31") == ["2026-01-31", "2026-02-28", "2026-03-31"]
      assert due_on(scope, "2026-01-30") == []
    end

    test "a paused template has nothing due", %{scope: scope, card: card} do
      template = netflix!(scope, card)
      {:ok, _} = Recurring.update(scope, template.id, %{"version" => 1, "paused" => true})
      assert due_on(scope, "2026-12-31") == []
    end
  end

  describe "paying" do
    test "posts the operation and moves on to the next date", %{scope: scope, card: card} do
      food = category_id(scope, "Groceries")
      template = netflix!(scope, card, %{"category_id" => food})

      {:ok, tx} = Recurring.pay(scope, template.id, %{"due_on" => "2026-01-31"})

      assert %{type: "expense", description: "Netflix", occurred_on: ~D[2026-01-31]} = tx
      assert [%{amount: 12_000_000, category_id: ^food}, _] = tx.entries
      assert balance(scope, card.id) == -12_000_000
      assert due_on(scope, "2026-03-31") == ["2026-02-28", "2026-03-31"]
    end

    test "the amount and date can differ from the template", %{scope: scope, card: card} do
      template = netflix!(scope, card)

      {:ok, tx} =
        Recurring.pay(scope, template.id, %{
          "due_on" => "2026-01-31",
          "occurred_on" => "2026-02-02",
          "amount" => "125000"
        })

      assert tx.occurred_on == ~D[2026-02-02]
      assert balance(scope, card.id) == -12_500_000
    end

    test "a template without an amount asks for it", %{scope: scope, card: card} do
      template = netflix!(scope, card, %{"amount" => nil, "description" => "Electricity"})

      assert {:error, {:invalid, %{"amount" => %{code: :required}}}} =
               Recurring.pay(scope, template.id, %{"due_on" => "2026-01-31"})

      assert {:ok, _} =
               Recurring.pay(scope, template.id, %{"due_on" => "2026-01-31", "amount" => "300"})
    end

    test "only the oldest due date can be paid, and only once", %{scope: scope, card: card} do
      template = netflix!(scope, card)

      assert {:error, {:invalid, %{"due_on" => %{code: :not_due, next: ~D[2026-01-31]}}}} =
               Recurring.pay(scope, template.id, %{"due_on" => "2026-02-28"})

      {:ok, _} = Recurring.pay(scope, template.id, %{"due_on" => "2026-01-31"})

      assert {:error, {:invalid, %{"due_on" => %{code: :not_due}}}} =
               Recurring.pay(scope, template.id, %{"due_on" => "2026-01-31"})

      assert balance(scope, card.id) == -12_000_000
    end

    test "a failed posting records no payment", %{scope: scope, card: card} do
      template = netflix!(scope, card)
      {:ok, _} = Accounts.update(scope, card.id, %{"archived" => true})

      assert {:error, {:invalid, %{"account_id" => %{code: :archived}}}} =
               Recurring.pay(scope, template.id, %{"due_on" => "2026-01-31"})

      assert hd(due_on(scope, "2026-01-31")) == "2026-01-31"
    end

    test "deleting the operation makes its date due again", %{scope: scope, card: card} do
      template = netflix!(scope, card)
      {:ok, tx} = Recurring.pay(scope, template.id, %{"due_on" => "2026-01-31"})
      :ok = Ledger.delete(scope, tx.id, %{"version" => tx.version})
      assert due_on(scope, "2026-01-31") == ["2026-01-31"]
    end

    test "skipping moves on without an operation", %{scope: scope, card: card} do
      template = netflix!(scope, card)
      {:ok, skipped} = Recurring.skip(scope, template.id, %{"due_on" => "2026-01-31"})
      assert skipped.last_due_on == ~D[2026-01-31]
      assert balance(scope, card.id) == 0
      assert due_on(scope, "2026-02-28") == ["2026-02-28"]
    end

    test "a skip can be taken back, the latest one only", %{scope: scope, card: card} do
      template = netflix!(scope, card)
      {:ok, _} = Recurring.skip(scope, template.id, %{"due_on" => "2026-01-31"})
      {:ok, skipped} = Recurring.skip(scope, template.id, %{"due_on" => "2026-02-28"})
      assert skipped.last_skipped

      assert {:error, {:invalid, %{"due_on" => %{code: :not_last}}}} =
               Recurring.unskip(scope, template.id, "2026-01-31")

      {:ok, back} = Recurring.unskip(scope, template.id, "2026-02-28")
      assert back.last_due_on == ~D[2026-01-31]
      assert hd(due_on(scope, "2026-02-28")) == "2026-02-28"

      assert {:error, :not_found} = Recurring.unskip(scope, template.id, "2026-02-28")
    end

    test "a paid date is not a skip to take back", %{scope: scope, card: card} do
      template = netflix!(scope, card)
      {:ok, _} = Recurring.pay(scope, template.id, %{"due_on" => "2026-01-31"})
      {:ok, paid} = Recurring.get(scope, template.id)
      refute paid.last_skipped

      assert {:error, {:invalid, %{"due_on" => %{code: :paid}}}} =
               Recurring.unskip(scope, template.id, "2026-01-31")
    end

    test "a transfer moves money between the accounts", %{scope: scope, cash: cash, card: card} do
      {:ok, template} =
        Recurring.create(scope, %{
          "type" => "transfer",
          "account_id" => cash.id,
          "to_account_id" => card.id,
          "amount" => "100000",
          "anchor_on" => "2026-01-10"
        })

      {:ok, %{type: "transfer"}} = Recurring.pay(scope, template.id, %{"due_on" => "2026-01-10"})
      assert balance(scope, card.id) == 10_000_000
    end
  end

  describe "creating" do
    test "from an operation already paid", %{scope: scope, card: card} do
      tx = post!(scope, %{"type" => "expense", "account_id" => card.id, "amount" => "120000"})
      template = netflix!(scope, card, %{"transaction_id" => tx.id})

      assert template.last_due_on == ~D[2026-01-31]
      assert due_on(scope, "2026-02-28") == ["2026-02-28"]

      assert {:error, {:invalid, %{"transaction_id" => %{code: :already_linked}}}} =
               Recurring.create(scope, %{
                 "type" => "expense",
                 "account_id" => card.id,
                 "transaction_id" => tx.id
               })
    end

    test "checks the fields", %{scope: scope, cash: cash, usd: usd} do
      assert {:error, {:invalid, errors}} =
               Recurring.create(scope, %{
                 "type" => "expense",
                 "account_id" => cash.id,
                 "unit" => "day",
                 "every" => 13
               })

      assert %{"unit" => %{code: :invalid_choice}, "every" => %{code: :out_of_range}} = errors

      assert {:error, {:invalid, %{"to_account_id" => %{code: :currency_mismatch}}}} =
               Recurring.create(scope, %{
                 "type" => "transfer",
                 "account_id" => cash.id,
                 "to_account_id" => usd.id
               })
    end

    test "an automatic template needs an amount", %{scope: scope, card: card} do
      assert {:error, {:invalid, %{"auto" => %{code: :requires_amount}}}} =
               Recurring.create(scope, %{
                 "type" => "expense",
                 "account_id" => card.id,
                 "auto" => true
               })
    end
  end

  describe "editing" do
    test "needs the current version", %{scope: scope, card: card} do
      template = netflix!(scope, card)

      {:ok, edited} =
        Recurring.update(scope, template.id, %{"version" => 1, "amount" => "130000"})

      assert {edited.amount, edited.version, edited.description} == {13_000_000, 2, "Netflix"}

      assert {:error, :stale} =
               Recurring.update(scope, template.id, %{"version" => 1, "amount" => "1"})
    end

    test "a new start comes after the latest paid date", %{scope: scope, card: card} do
      template = netflix!(scope, card)
      {:ok, _} = Recurring.pay(scope, template.id, %{"due_on" => "2026-01-31"})
      {:ok, template} = Recurring.get(scope, template.id)

      assert {:error, {:invalid, %{"anchor_on" => %{code: :not_after_paid}}}} =
               Recurring.update(scope, template.id, %{
                 "version" => template.version,
                 "anchor_on" => "2026-01-20"
               })

      {:ok, moved} =
        Recurring.update(scope, template.id, %{
          "version" => template.version,
          "anchor_on" => "2026-02-10"
        })

      assert due_on(scope, "2026-03-31") == ["2026-02-10", "2026-03-10"]

      assert {:ok, _} =
               Recurring.update(scope, template.id, %{
                 "version" => moved.version,
                 "amount" => "130000"
               })
    end

    test "deleting keeps the posted operations", %{scope: scope, card: card} do
      template = netflix!(scope, card)
      {:ok, tx} = Recurring.pay(scope, template.id, %{"due_on" => "2026-01-31"})
      {:ok, _} = Recurring.delete(scope, template.id)
      assert {:ok, _} = Ledger.get(scope, tx.id)
      assert Recurring.list(scope) == []
    end
  end

  test "automatic templates are paid up to today", %{scope: scope, card: card} do
    today = Workspaces.today(scope)
    anchor = Date.shift(today, month: -1)

    netflix!(scope, card, %{"auto" => true, "anchor_on" => Date.to_iso8601(anchor)})
    netflix!(scope, card, %{"anchor_on" => Date.to_iso8601(anchor)})

    assert {:ok, %{"posted" => %{} = posted}} = Recurring.post_auto()
    assert posted == %{scope.workspace_id => 2}
    assert {:ok, %{"posted" => again}} = Recurring.post_auto()
    assert again == %{}

    other = register!()

    assert {:ok, %{"posted" => none}} =
             Recurring.post_auto(%{"workspace_id" => other.scope.workspace_id})

    assert none == %{}

    assert balance(scope, card.id) == -24_000_000
    assert length(due_on(scope, Date.to_iso8601(today))) == 2
  end

  test "templates stay inside their workspace", %{scope: scope, card: card} do
    template = netflix!(scope, card)
    other = register!()

    assert {:error, :not_found} = Recurring.get(other.scope, template.id)

    assert {:error, :not_found} =
             Recurring.pay(other.scope, template.id, %{"due_on" => "2026-01-31"})

    assert Recurring.list(other.scope) == []
  end
end
