defmodule Networth.RatesTest do
  use Networth.DataCase

  alias Networth.Rates

  setup do
    %{scope: scope} = ctx = register!()
    {:ok, _} = Workspaces.update(scope, %{"base_currency" => "UZS"})
    today = Workspaces.today(scope)

    DB.query!(
      """
      INSERT INTO exchange_rates (source, currency, quote, on_date, rate) VALUES
        ('ecb', 'EUR', 'USD', $1, 1.1), ('cbu', 'USD', 'UZS', $1, 12000.45),
        ('cbu', 'EUR', 'UZS', $1, 13200), ('cbu', 'JPY', 'UZS', $1, 80.5)
      """,
      [today]
    )

    Map.put(ctx, :today, today)
  end

  test "the workspace's own rate over the sources'", %{scope: s, today: today} do
    assert %{source: "cbu"} = Rates.rate(s, "USD", "UZS", today)
    :ok = Rates.set_custom(s, %{"currency" => "USD", "quote" => "UZS", "rate" => "12700"})
    assert %{source: "custom", rate: rate} = Rates.rate(s, "UZS", "USD", today)
    assert Decimal.equal?(Decimal.round(rate, 8), Decimal.new("0.00007874"))
    assert %{source: nil} = Rates.rate(s, "UZS", "UZS", today)
  end

  test "one estimate is one bank's: the base currency's first", %{scope: s, today: today} do
    # Kept in sums: dollars in euros by the Central Bank of Uzbekistan too.
    assert %{source: "cbu", rate: rate} = Rates.rate(s, "USD", "EUR", today)
    assert Decimal.equal?(Decimal.round(rate, 6), Decimal.new("0.909125"))

    {:ok, _} = Workspaces.update(s, %{"base_currency" => "EUR"})
    assert %{source: "ecb"} = Rates.rate(s, "USD", "EUR", today)
    assert %{source: "cbu"} = Rates.rate(s, "UZS", "EUR", today)
  end

  test "amounts add up in one currency, rounded once to whole units", %{
    scope: s,
    today: today
  } do
    amounts = [
      %{currency: "UZS", amount: 100_000_000},
      %{currency: "USD", amount: 1050},
      %{currency: "USD", amount: 50},
      %{currency: "GEL", amount: 5000},
      %{currency: "EUR", amount: 0}
    ]

    # 1 000 000 UZS + 11 USD × 12 000.45 = 1 132 004.95, about 1 132 005 UZS;
    # GEL has no rate.
    assert %{currency: "UZS", amount: 113_200_500, missing: ["GEL"], rates: [usd]} =
             Rates.convert(s, amounts, "UZS", today)

    assert %{from: "USD", to: "UZS", source: "cbu"} = usd

    # JPY has no minor units: 1 USD = 12 000.45 / 80.5 = 149.0739… JPY.
    assert %{amount: 149, missing: []} =
             Rates.convert(s, [%{currency: "USD", amount: 100}], "JPY", today)
  end

  test "the base currency and the rates of the others against it", %{scope: s} do
    for {name, currency} <- [
          {"Cash", "UZS"},
          {"Card", "UZS"},
          {"Dollars", "USD"},
          {"Lari", "GEL"}
        ],
        do: account!(s, %{"name" => name, "currency" => currency})

    assert {:ok, %{base_currency: "UZS", currencies: [gel, usd]}} = Rates.overview(s)
    assert %{currency: "GEL", rate: nil} = gel
    assert %{currency: "USD", rate: %{source: "cbu"}} = usd
  end

  test "groups a client added up, each by its day's rates", %{scope: s, today: today} do
    groups = [
      %{
        "on" => Date.to_iso8601(today),
        "amounts" => [
          %{"currency" => "UZS", "amount" => "-280000"},
          %{"currency" => "USD", "amount" => "-22.99"}
        ]
      },
      %{"on" => "2020-01-01", "amounts" => [%{"currency" => "USD", "amount" => "10"}]}
    ]

    # −280 000 − 22.99 × 12 000.45 = −555 890.35, about −555 890 UZS; nothing
    # before the first rate.
    assert {:ok, [day, before]} = Rates.estimate(s, %{"groups" => groups})
    assert %{currency: "UZS", amount: -55_589_000, missing: []} = day
    assert %{amount: 0, missing: ["USD"]} = before

    assert {:ok, [%{currency: "USD"}]} =
             Rates.estimate(s, %{"groups" => Enum.take(groups, 1), "in" => "USD"})

    assert {:error, {:invalid, %{"groups" => _}}} =
             Rates.estimate(s, %{"groups" => [%{"on" => "nope", "amounts" => []}]})
  end
end
