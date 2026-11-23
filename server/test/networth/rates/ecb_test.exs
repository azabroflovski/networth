defmodule Networth.Rates.ECBTest do
  use ExUnit.Case, async: true

  alias Networth.Rates.ECB

  test "a range of days as the bank gives it: one euro in each currency" do
    Req.Test.stub(Networth.Rates.ECB, fn conn ->
      assert %{"startPeriod" => "2026-11-13", "endPeriod" => "2026-11-17"} =
               Plug.Conn.fetch_query_params(conn).query_params

      Plug.Conn.send_resp(conn, 200, """
      KEY,FREQ,CURRENCY,CURRENCY_DENOM,EXR_TYPE,EXR_SUFFIX,TIME_PERIOD,OBS_VALUE
      EXR.D.USD.EUR.SP00.A,D,USD,EUR,SP00,A,2026-11-13,1.0975
      EXR.D.USD.EUR.SP00.A,D,USD,EUR,SP00,A,2026-11-17,1.0989
      EXR.D.JPY.EUR.SP00.A,D,JPY,EUR,SP00,A,2026-11-17,175.05
      """)
    end)

    assert {:ok, [first | _] = quotes} = ECB.quotes(Date.range(~D[2026-11-13], ~D[2026-11-17]))
    assert length(quotes) == 3
    assert %{on: ~D[2026-11-13], currency: "EUR", quote: "USD"} = first
    assert Decimal.equal?(first.rate, Decimal.new("1.0975"))
  end

  test "no rates set on those days is nothing, not a failure" do
    Req.Test.stub(Networth.Rates.ECB, &Plug.Conn.send_resp(&1, 200, ""))
    assert ECB.quotes(Date.range(~D[2026-11-14], ~D[2026-11-15])) == {:ok, []}
  end

  test "an error is said" do
    Req.Test.stub(Networth.Rates.ECB, &Plug.Conn.send_resp(&1, 503, ""))
    assert {:error, {:ecb_answered, 503}} = ECB.quotes(Date.range(~D[2026-11-17], ~D[2026-11-17]))
  end
end
