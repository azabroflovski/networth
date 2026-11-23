defmodule Networth.Recurring.CostsTest do
  use Networth.DataCase

  alias Networth.Recurring

  setup :ledger_setup

  setup %{scope: scope} do
    {:ok, _} = Workspaces.update(scope, %{"base_currency" => "UZS"})

    DB.query!("""
    INSERT INTO exchange_rates (source, currency, quote, on_date, rate)
    VALUES ('cbu', 'USD', 'UZS', '2026-01-01', 12000)
    """)

    :ok
  end

  defp template!(scope, attrs) do
    {:ok, template} =
      Recurring.create(
        scope,
        Map.merge(%{"type" => "expense", "anchor_on" => "2026-01-31"}, attrs)
      )

    template
  end

  test "active templates with an amount, per currency and in the base one", ctx do
    %{scope: scope, card: card, cash: cash, usd: usd} = ctx

    template!(scope, %{"account_id" => card.id, "amount" => "120000"})
    template!(scope, %{"account_id" => card.id, "amount" => "300", "every" => 3})
    template!(scope, %{"account_id" => usd.id, "amount" => "10", "unit" => "week", "every" => 2})
    template!(scope, %{"type" => "income", "account_id" => card.id, "amount" => "1000000"})
    # Not counted: an amount that changes, a paused one, a transfer.
    template!(scope, %{"account_id" => card.id})
    paused = template!(scope, %{"account_id" => card.id, "amount" => "50000"})

    {:ok, _} =
      Recurring.update(scope, paused.id, %{"version" => paused.version, "paused" => true})

    template!(scope, %{
      "type" => "transfer",
      "account_id" => cash.id,
      "to_account_id" => card.id,
      "amount" => "5000"
    })

    assert {:ok, %{expense: expense, income: income}} = Recurring.costs(scope)

    # A year: 1 440 000 + 1 200 UZS; 26 times 10 USD.
    assert expense.currencies == [
             %{currency: "USD", month: 2166, half: 13_000, year: 26_000},
             %{currency: "UZS", month: 12_010_000, half: 72_060_000, year: 144_120_000}
           ]

    # 120 100 + 21.66 × 12 000 = 380 020 UZS a month.
    assert %{currency: "UZS", amount: 38_002_000, missing: [], parts: [uzs, usd]} =
             expense.total.month

    assert %{currency: "UZS", converted: 12_010_000, rate: nil} = uzs
    assert %{currency: "USD", amount: 2166, converted: 25_992_000, rate: %{from: "USD"}} = usd
    assert expense.total.year.amount == 456_120_000

    assert [%{currency: "UZS", month: 100_000_000}] = income.currencies
  end
end
