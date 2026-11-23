defmodule Networth.Rates.CBUTest do
  use ExUnit.Case, async: true

  alias Networth.Rates.CBU

  test "a day as the bank gives it: each currency in UZS, the nominal divided out" do
    Req.Test.stub(Networth.Rates.CBU, fn conn ->
      assert List.last(conn.path_info) == "2026-11-15"

      Req.Test.json(conn, [
        %{"Ccy" => "USD", "Nominal" => "1", "Rate" => "12010.45", "Date" => "14.11.2026"},
        %{"Ccy" => "IDR", "Nominal" => "10", "Rate" => "6.59", "Date" => "14.11.2026"}
      ])
    end)

    # A Sunday: the rates set on Saturday.
    assert {:ok, [usd, idr]} = CBU.quotes(Date.range(~D[2026-11-15], ~D[2026-11-15]))
    assert %{on: ~D[2026-11-14], currency: "USD", quote: "UZS"} = usd
    assert Decimal.equal?(idr.rate, Decimal.new("0.659"))
  end

  test "an error is said" do
    Req.Test.stub(Networth.Rates.CBU, &Plug.Conn.send_resp(&1, 503, ""))
    assert {:error, {:cbu_answered, 503}} = CBU.quotes(Date.range(~D[2026-11-17], ~D[2026-11-17]))
  end
end
