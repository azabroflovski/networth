defmodule Networth.Ledger.HistoryTest do
  use Networth.DataCase

  setup :ledger_setup

  describe "listing" do
    test "filters by person: their accounts in every currency", %{
      scope: scope,
      cash: cash,
      usd: usd
    } do
      sasha = person!(scope, "Sasha")
      sasha_uzs = person_account!(scope, "UZS", sasha)
      sasha_usd = person_account!(scope, "USD", sasha)
      other = person_account!(scope, "UZS")

      give = fn from, to, amount ->
        post!(scope, %{
          "type" => "transfer",
          "from_account_id" => from.id,
          "to_account_id" => to.id,
          "amount" => amount
        })
      end

      a = give.(cash, sasha_uzs, "1000")
      b = give.(sasha_usd, usd, "10")
      give.(cash, other, "500")
      post!(scope, %{"type" => "expense", "account_id" => cash.id, "amount" => "100"})

      {:ok, %{transactions: listed}} = Ledger.list(scope, %{"person_id" => sasha.id})
      assert Enum.map(listed, & &1.id) |> Enum.sort() == Enum.sort([a.id, b.id])
    end

    test "filters by account, category (with subcategories, or none), tag, type and date", %{
      scope: scope,
      cash: cash,
      card: card
    } do
      food = category_id(scope, "Groceries")
      {:ok, cafe} = Categories.create(scope, %{"name" => "Cafe", "parent_id" => food})
      {:ok, friends} = Tags.create(scope, %{"name" => "Friends"})

      a =
        post!(scope, %{
          "type" => "expense",
          "account_id" => cash.id,
          "amount" => "1",
          "category_id" => food,
          "occurred_on" => "2026-10-01"
        })

      b =
        post!(scope, %{
          "type" => "expense",
          "account_id" => card.id,
          "amount" => "1",
          "category_id" => cafe.id,
          "tag_ids" => [friends.id],
          "occurred_on" => "2026-10-05"
        })

      c =
        post!(scope, %{
          "type" => "income",
          "account_id" => card.id,
          "amount" => "5",
          "occurred_on" => "2026-10-10"
        })

      ids = fn filters ->
        {:ok, %{transactions: txs}} = Ledger.list(scope, filters)
        Enum.map(txs, & &1.id)
      end

      assert ids.(%{"category_id" => food}) == [b.id, a.id]
      assert ids.(%{"category_id" => cafe.id}) == [b.id]
      # Income or spending in no category; opening balances are neither.
      assert ids.(%{"category_id" => "none"}) == [c.id]
      assert ids.(%{"tag_id" => friends.id}) == [b.id]
      assert ids.(%{"type" => "expense", "account_id" => card.id}) == [b.id]
      assert ids.(%{"type" => "expense", "from" => "2026-10-02", "to" => "2026-10-09"}) == [b.id]
      assert length(ids.(%{"limit" => "2"})) == 2
      assert {:error, {:invalid, %{"limit" => _}}} = Ledger.list(scope, %{"limit" => "1000"})
    end

    test "the type says what an operation is: anything with a person is a debt",
         %{scope: scope, cash: cash, card: card} do
      sasha = person_account!(scope, "UZS", person!(scope, "Sasha"))

      transfer = fn from, to ->
        post!(scope, %{
          "type" => "transfer",
          "from_account_id" => from.id,
          "to_account_id" => to.id,
          "amount" => "10"
        }).id
      end

      own = transfer.(cash, card)
      lent = transfer.(cash, sasha)

      forgiven =
        post!(scope, %{"type" => "expense", "account_id" => sasha.id, "amount" => "5"}).id

      ids = fn type ->
        {:ok, %{transactions: list}} = Ledger.list(scope, %{"type" => type})
        list |> Enum.map(& &1.id) |> Enum.sort()
      end

      assert ids.("transfer") == [own]
      assert ids.("debt") == Enum.sort([lent, forgiven])

      # A debt there already is an opening balance, yet the debts filter finds it.
      brother =
        person_account!(scope, "UZS", person!(scope, "Brother"), %{"opening_balance" => "-80"})

      {:ok, %{transactions: [opening]}} = Ledger.list(scope, %{"account_id" => brother.id})
      assert opening.type == "opening_balance"
      assert ids.("debt") == Enum.sort([lent, forgiven, opening.id])
      assert opening.id in ids.("opening_balance")

      # Edited in its form, it is classified again.
      {:ok, debt} = Ledger.get(scope, lent)

      assert {:ok, %{type: "transfer"}} =
               Ledger.update(scope, lent, %{
                 "version" => debt.version,
                 "type" => "transfer",
                 "from_account_id" => cash.id,
                 "to_account_id" => card.id,
                 "amount" => "10"
               })
    end

    test "searches the description and category names, literally", %{scope: scope, cash: cash} do
      expense = fn description, category ->
        post!(scope, %{
          "type" => "expense",
          "account_id" => cash.id,
          "amount" => "1",
          "description" => description,
          "category_id" => category && category_id(scope, category)
        }).id
      end

      hetzner = expense.("Hetzner server", nil)
      lunch = expense.(nil, "Groceries")
      discount = expense.("100% off", nil)
      groceries = expense.("Продукты", nil)
      _other = expense.("Taxi", nil)

      ids = fn q ->
        {:ok, %{transactions: list}} = Ledger.list(scope, %{"q" => q})
        list |> Enum.map(& &1.id) |> Enum.sort()
      end

      assert ids.("hetzner") == [hetzner]
      assert ids.("grocer") == [lunch]
      assert ids.("%") == [discount]
      assert ids.("_") == []
      assert ids.("прод") == [groceries]
    end

    test "text that reads as an amount finds operations of that amount, in any currency",
         %{scope: scope, cash: cash, usd: usd} do
      spend = fn account, amount ->
        post!(scope, %{"type" => "expense", "account_id" => account.id, "amount" => amount}).id
      end

      lunch = spend.(cash, "30000")
      coffee = spend.(usd, "12.5")
      _taxi = spend.(cash, "45000")

      ids = fn q ->
        {:ok, %{transactions: list}} = Ledger.list(scope, %{"q" => q})
        Enum.map(list, & &1.id)
      end

      assert ids.("30 000") == [lunch]
      assert ids.("30000.00") == [lunch]
      assert ids.("12,50") == [coffee]
      assert ids.("-12.5") == [coffee]
      assert ids.("12,505") == []
      assert {:ok, %{count: 1}} = Ledger.totals(scope, %{"q" => "30 000"})
    end

    test "sorts by amount in blocks by currency, page after page",
         %{scope: scope, cash: cash, card: card, usd: usd} do
      expense = fn account, amount ->
        post!(scope, %{"type" => "expense", "account_id" => account.id, "amount" => amount})
      end

      expense.(cash, "30")
      expense.(usd, "5")
      expense.(cash, "700")
      expense.(card, "30")
      expense.(usd, "40")

      walk = fn params ->
        Stream.unfold({:start, nil}, fn
          {:done, _} ->
            nil

          {_, cursor} ->
            {:ok, page} =
              Ledger.list(scope, Map.merge(params, %{"limit" => "2", "cursor" => cursor}))

            {page.transactions, {if(page.next_cursor, do: :more, else: :done), page.next_cursor}}
        end)
        |> Enum.flat_map(& &1)
        |> Enum.map(fn tx ->
          own = tx.entries |> Enum.reject(&(&1.account_type in ~w(expense opening_balance)))
          [entry] = own
          {entry.currency, abs(entry.amount)}
        end)
      end

      # The opening balances (1 000 000 UZS, 500 USD) are operations too.
      assert walk.(%{"sort" => "amount_desc", "type" => "expense"}) == [
               {"USD", 4_000},
               {"USD", 500},
               {"UZS", 70_000},
               {"UZS", 3_000},
               {"UZS", 3_000}
             ]

      assert walk.(%{"sort" => "amount_asc"}) == [
               {"USD", 500},
               {"USD", 4_000},
               {"USD", 50_000},
               {"UZS", 3_000},
               {"UZS", 3_000},
               {"UZS", 70_000},
               {"UZS", 100_000_000}
             ]

      assert {:error, {:invalid, %{"cursor" => %{code: :invalid_cursor}}}} =
               Ledger.list(scope, %{
                 "sort" => "date",
                 "cursor" => Base.url_encode64("UZS/1/#{missing_id()}", padding: false)
               })
    end

    test "on an account, a transfer sorts by what that account moved",
         %{scope: scope, cash: cash, card: card} do
      post!(scope, %{
        "type" => "transfer",
        "from_account_id" => cash.id,
        "to_account_id" => card.id,
        "amount" => "50"
      })

      post!(scope, %{"type" => "expense", "account_id" => card.id, "amount" => "20"})

      {:ok, %{transactions: list}} =
        Ledger.list(scope, %{"account_id" => card.id, "sort" => "amount_desc"})

      assert Enum.map(list, & &1.type) == ["transfer", "expense"]
    end

    test "cursor pagination walks every transaction exactly once", %{scope: scope, cash: cash} do
      # Several transactions share a date, so the order relies on the id tie-break.
      for {date, i} <-
            Enum.with_index(~w(2026-10-01 2026-10-01 2026-10-01 2026-10-02 2026-10-03 2026-10-03)) do
        post!(scope, %{
          "type" => "expense",
          "account_id" => cash.id,
          "amount" => "#{i + 1}",
          "occurred_on" => date
        })
      end

      {:ok, %{transactions: all, next_cursor: nil}} = Ledger.list(scope, %{"limit" => "200"})

      pages =
        Stream.unfold(%{"limit" => "2"}, fn
          nil ->
            nil

          params ->
            {:ok, page} = Ledger.list(scope, params)
            next = page.next_cursor && Map.put(params, "cursor", page.next_cursor)
            {page.transactions, next}
        end)
        |> Enum.to_list()

      # 6 expenses + 2 opening balances from setup = 8 rows.
      assert Enum.map(pages, &length/1) == [2, 2, 2, 2]
      assert pages |> List.flatten() |> Enum.map(& &1.id) == Enum.map(all, & &1.id)
    end

    test "the last full page has no next cursor", %{scope: scope, cash: cash} do
      # With the 2 opening balances from setup there are exactly 3 rows.
      post!(scope, %{"type" => "expense", "account_id" => cash.id, "amount" => "1"})

      assert {:ok, %{transactions: [_, _, _], next_cursor: nil}} =
               Ledger.list(scope, %{"limit" => "3"})
    end

    test "a cursor combines with filters and is stable when new transactions arrive",
         %{scope: scope, cash: cash, card: card} do
      for i <- 1..3,
          do:
            post!(scope, %{
              "type" => "income",
              "account_id" => card.id,
              "amount" => "#{i}",
              "occurred_on" => "2026-10-0#{i}"
            })

      {:ok, first} = Ledger.list(scope, %{"account_id" => card.id, "limit" => "2"})

      post!(scope, %{
        "type" => "income",
        "account_id" => card.id,
        "amount" => "9",
        "occurred_on" => "2026-10-09"
      })

      post!(scope, %{
        "type" => "expense",
        "account_id" => cash.id,
        "amount" => "1",
        "occurred_on" => "2026-10-01"
      })

      {:ok, second} =
        Ledger.list(scope, %{
          "account_id" => card.id,
          "limit" => "2",
          "cursor" => first.next_cursor
        })

      assert Enum.map(first.transactions ++ second.transactions, & &1.occurred_on) ==
               [~D[2026-10-03], ~D[2026-10-02], ~D[2026-10-01]]

      assert second.next_cursor == nil
    end

    test "rejects a malformed cursor", %{scope: scope} do
      for cursor <- [
            "garbage",
            Base.url_encode64("2026-10-01/not-a-uuid"),
            Base.url_encode64("x/y/z")
          ] do
        assert {:error, {:invalid, %{"cursor" => %{code: :invalid_cursor}}}} =
                 Ledger.list(scope, %{"cursor" => cursor})
      end
    end

    test "tags on a posted transaction can be replaced", %{scope: scope, cash: cash} do
      {:ok, a} = Tags.create(scope, %{"name" => "A"})
      {:ok, b} = Tags.create(scope, %{"name" => "B"})

      tx =
        post!(scope, %{
          "type" => "expense",
          "account_id" => cash.id,
          "amount" => "1",
          "tag_ids" => [a.id]
        })

      assert {:ok, %{tag_ids: [b_id]} = tx} =
               Ledger.update(scope, tx.id, %{"version" => tx.version, "tag_ids" => [b.id]})

      assert b_id == b.id

      assert {:ok, %{tag_ids: []}} =
               Ledger.update(scope, tx.id, %{"version" => tx.version, "tag_ids" => []})
    end
  end

  describe "totals" do
    test "over a period, the same as the report: spent, came in, how many", %{
      scope: scope,
      cash: cash,
      card: card,
      usd: usd
    } do
      on = fn day, attrs -> post!(scope, Map.put(attrs, "occurred_on", "2026-10-#{day}")) end

      on.("02", %{
        "type" => "expense",
        "account_id" => cash.id,
        "lines" => [
          %{"amount" => "200000", "category_id" => category_id(scope, "Groceries")},
          %{"amount" => "50000"}
        ]
      })

      on.("03", %{"type" => "income", "account_id" => card.id, "amount" => "900000"})
      on.("04", %{"type" => "expense", "account_id" => usd.id, "amount" => "12.5"})

      on.("05", %{
        "type" => "transfer",
        "from_account_id" => cash.id,
        "to_account_id" => card.id,
        "amount" => "1000"
      })

      on.("06", %{
        "type" => "transfer",
        "from_account_id" => cash.id,
        "to_account_id" => person_account!(scope, "UZS").id,
        "amount" => "300"
      })

      period = %{"from" => "2026-10-01", "to" => "2026-10-31"}
      {:ok, totals} = Ledger.totals(scope, period)
      {:ok, report} = Networth.Reports.income_expense(scope, period)

      assert totals.count == 5

      assert Enum.map(totals.currencies, &{&1.currency, &1.spent, &1.received}) ==
               Enum.map(report.currencies, &{&1.currency, &1.expense.total, &1.income.total})

      # In the base currency, the 12.50 USD by its day's rate; without the
      # base set, the workspace's own currency.
      {:ok, _} = Workspaces.update(scope, %{"base_currency" => "UZS"})

      DB.query!("""
      INSERT INTO exchange_rates (source, currency, quote, on_date, rate)
      VALUES ('cbu', 'USD', 'UZS', '2026-10-01', 12000)
      """)

      {:ok, %{total: %{spent: spent, received: received}}} = Ledger.totals(scope, period)
      assert %{currency: "UZS", amount: 40_000_000, missing: [], parts: [uzs, usd]} = spent
      assert {uzs.converted, usd.amount, usd.converted} == {25_000_000, 1250, 15_000_000}
      assert received.amount == 90_000_000
    end

    test "a category counts its own lines, not the rest of a split receipt; other filters the whole operation",
         %{scope: scope, cash: cash} do
      food = category_id(scope, "Groceries")
      {:ok, household} = Categories.create(scope, %{"name" => "Household", "kind" => "expense"})

      post!(scope, %{
        "type" => "expense",
        "account_id" => cash.id,
        "description" => "Makro",
        "lines" => [
          %{"amount" => "200000", "category_id" => food},
          %{"amount" => "100000", "category_id" => household.id}
        ]
      })

      post!(scope, %{"type" => "expense", "account_id" => cash.id, "amount" => "7000"})

      spent = fn filters ->
        {:ok, %{count: count, currencies: [uzs]}} = Ledger.totals(scope, filters)
        {count, uzs.spent}
      end

      {1, food_spent} = spent.(%{"category_id" => food})
      {1, household_spent} = spent.(%{"category_id" => household.id})
      {1, makro} = spent.(%{"q" => "makro"})
      {1, none} = spent.(%{"category_id" => "none"})
      {2, all} = spent.(%{"type" => "expense"})

      assert food_spent == 2 * household_spent
      assert makro == food_spent + household_spent
      assert all == makro + none
    end

    test "nothing found, and filters checked as the list checks them", %{scope: scope} do
      assert {:ok, %{count: 0, currencies: []}} = Ledger.totals(scope, %{"q" => "nothing"})

      assert {:error, {:invalid, %{"type" => _, "from" => _}}} =
               Ledger.totals(scope, %{"type" => "nope", "from" => "yesterday"})
    end
  end
end
