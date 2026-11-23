defmodule Networth.Web.RatesTest do
  @moduledoc "Rates over HTTP: a workspace's, its own set and cleared; the sources' to look at."
  use Networth.ConnCase

  test "see the rates against the base currency, set one's own, go back to the sources'" do
    {token, ws} = register("rates@example.com")
    base = "/api/workspaces/#{ws}"

    {200, _} = request(:patch, base, %{base_currency: "UZS"}, token)

    for {name, currency} <- [{"Cash", "UZS"}, {"Dollars", "USD"}] do
      {201, _} =
        request(:post, "#{base}/accounts", %{name: name, type: "cash", currency: currency}, token)
    end

    assert {200, %{"rates" => %{"base_currency" => "UZS", "currencies" => [usd]}}} =
             request(:get, "#{base}/rates", nil, token)

    assert usd == %{"currency" => "USD", "rate" => nil}

    # Typed one sum in dollars, said one dollar in sums.
    assert {200, %{"rates" => %{"currencies" => [%{"rate" => rate}]}}} =
             request(:put, "#{base}/rates/UZS/USD", %{rate: "0.00008"}, token)

    assert %{"unit" => "USD", "quote" => "UZS", "rate" => "12500", "source" => "custom"} = rate

    assert {422, %{"errors" => %{"quote" => %{"code" => "same_as"}}}} =
             request(:put, "#{base}/rates/UZS/UZS", %{rate: "1"}, token)

    assert {200, %{"rates" => %{"currencies" => [%{"rate" => nil}]}}} =
             request(:delete, "#{base}/rates/USD/UZS", nil, token)
  end

  test "the sources and each one's latest rates, as it gives them" do
    {token, _} = register("sources@example.com")

    DB.query!("""
    INSERT INTO exchange_rates (source, currency, quote, on_date, rate) VALUES
      ('cbu', 'USD', 'UZS', '2026-11-13', 12000), ('cbu', 'USD', 'UZS', '2026-11-17', 12010.45),
      ('cbu', 'IDR', 'UZS', '2026-11-17', 0.659), ('ecb', 'EUR', 'USD', '2026-11-17', 1.0542)
    """)

    assert {200, %{"sources" => [ecb, cbu]}} = request(:get, "/api/rates/sources", nil, token)

    assert %{"name" => "ecb", "home" => "EUR", "on" => "2026-11-17", "updated_at" => "20" <> _} =
             ecb

    assert cbu["home"] == "UZS"

    assert {200, %{"source" => %{"name" => "cbu", "on" => "2026-11-17", "rates" => [idr, usd]}}} =
             request(:get, "/api/rates/sources/cbu", nil, token)

    assert idr == %{"unit" => "IDR", "quote" => "UZS", "rate" => "0.659", "on" => "2026-11-17"}
    assert %{"unit" => "USD", "rate" => "12010.45"} = usd

    assert {200, %{"source" => %{"rates" => [%{"unit" => "EUR", "quote" => "USD"}]}}} =
             request(:get, "/api/rates/sources/ecb", nil, token)

    assert {404, _} = request(:get, "/api/rates/sources/fed", nil, token)
    assert {401, _} = request(:get, "/api/rates/sources", nil, nil)
  end

  test "estimates of groups a client added up" do
    {token, ws} = register("estimates@example.com")
    base = "/api/workspaces/#{ws}"
    {200, _} = request(:patch, base, %{base_currency: "UZS"}, token)

    DB.query!(
      "INSERT INTO exchange_rates (source, currency, quote, on_date, rate) VALUES ('cbu', 'USD', 'UZS', '2026-11-01', 12000)"
    )

    groups = [
      %{
        on: "2026-11-18",
        amounts: [%{currency: "UZS", amount: "-280000"}, %{currency: "USD", amount: "-10"}]
      }
    ]

    assert {200, %{"estimates" => [estimate]}} =
             request(:post, "#{base}/rates/estimates", %{groups: groups}, token)

    assert %{"currency" => "UZS", "amount" => "-400000.00", "missing" => []} = estimate

    assert {422, %{"errors" => %{"groups" => _}}} =
             request(:post, "#{base}/rates/estimates", %{groups: "nope"}, token)
  end
end
