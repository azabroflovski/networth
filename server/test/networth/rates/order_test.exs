defmodule Networth.Rates.OrderTest do
  use ExUnit.Case, async: true

  alias Networth.Rates.{Order, Source}

  defp order(from, to, base \\ nil) do
    sources =
      for {name, home} <- [{"ecb", "EUR"}, {"cbu", "UZS"}, {"nbk", "KZT"}],
          do: %Source{name: name, home: home, module: nil, asks: :days, timezone: "UTC"}

    from |> Order.order(to, base, sources) |> Enum.map(& &1.name)
  end

  test "the bank of the currency valued in first, then of the one valued, then as listed" do
    assert order("USD", "UZS") == ["cbu", "ecb", "nbk"]
    assert order("KZT", "UZS") == ["cbu", "nbk", "ecb"]
    assert order("UZS", "KZT") == ["nbk", "cbu", "ecb"]
    assert order("KZT", "USD") == ["nbk", "ecb", "cbu"]
  end

  test "the bank of the workspace's base currency before all" do
    assert order("USD", "EUR", "UZS") == ["cbu", "ecb", "nbk"]
    assert order("KZT", "EUR", "UZS") == ["cbu", "ecb", "nbk"]
    # A base currency without a bank here changes nothing.
    assert order("USD", "EUR", "USD") == ["ecb", "cbu", "nbk"]
  end

  test "neither currency's bank: as listed" do
    assert order("USD", "GBP") == ["ecb", "cbu", "nbk"]
  end
end
