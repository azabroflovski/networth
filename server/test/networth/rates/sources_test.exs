defmodule Networth.Rates.SourcesTest do
  use Networth.DataCase

  alias Networth.Rates.Sources

  # Both banks set a rate every day they are asked for, and the asked
  # ranges are kept to look at.
  defp banks(cbu_status \\ 200) do
    test = self()

    Req.Test.stub(Networth.Rates.ECB, fn conn ->
      %{"startPeriod" => first, "endPeriod" => last} =
        Plug.Conn.fetch_query_params(conn).query_params

      send(test, {:ecb, first, last})
      days = Date.range(Date.from_iso8601!(first), Date.from_iso8601!(last))

      rows =
        for day <- days,
            {code, rate} <- [{"USD", "1.1"}, {"GBP", "0.85"}],
            do: "EXR.D.#{code}.EUR.SP00.A,D,#{code},EUR,SP00,A,#{day},#{rate}\n"

      Plug.Conn.send_resp(
        conn,
        200,
        "KEY,FREQ,CURRENCY,CURRENCY_DENOM,EXR_TYPE,EXR_SUFFIX,TIME_PERIOD,OBS_VALUE\n#{rows}"
      )
    end)

    Req.Test.stub(Networth.Rates.CBU, fn conn ->
      day = conn.path_info |> List.last() |> Date.from_iso8601!()
      send(test, {:cbu, day})
      date = Calendar.strftime(day, "%d.%m.%Y")

      conn
      |> Plug.Conn.put_status(cbu_status)
      |> Req.Test.json([
        %{"Ccy" => "USD", "Nominal" => "1", "Rate" => "12000", "Date" => date},
        %{"Ccy" => "EUR", "Nominal" => "1", "Rate" => "13200", "Date" => date},
        %{"Ccy" => "XDR", "Nominal" => "1", "Rate" => "16500", "Date" => date}
      ])
    end)
  end

  defp asked(kind) do
    receive do
      {^kind, _, _} = m -> [m | asked(kind)]
      {^kind, _} = m -> [m | asked(kind)]
    after
      0 -> []
    end
  end

  defp count(sql), do: DB.one("SELECT count(*)::int AS n FROM exchange_rates WHERE #{sql}").n

  test "fetches what each source is missing, back to the history's start, then only today" do
    banks()
    assert {:ok, %{"fetched" => %{"ecb" => ecb_days, "cbu" => 13}}} = Sources.fetch()
    assert ecb_days > 365

    # The ECB in one request, the bank of Uzbekistan today and 12 month ends.
    assert [_] = asked(:ecb)
    assert length(asked(:cbu)) == 13

    # Kept as each gives them; a currency the app does not know is left out.
    assert count("source = 'ecb' AND currency = 'EUR' AND quote = 'USD'") == ecb_days
    assert count("source = 'cbu' AND quote = 'UZS' AND currency = 'USD'") == 13
    assert count("currency = 'XDR'") == 0

    assert {:ok, %{"fetched" => %{"ecb" => 0, "cbu" => 0}}} = Sources.fetch()
    assert asked(:ecb) == []
    assert asked(:cbu) == []
  end

  @tag capture_log: true
  test "a source that fails does not keep the other from being fetched" do
    banks(503)

    assert {:error, %{failed: %{"cbu" => {:cbu_answered, 503}}, fetched: %{"ecb" => _}}} =
             Sources.fetch()

    assert count("source = 'ecb'") > 0
  end

  describe "rate/3" do
    setup do
      DB.query!("""
      INSERT INTO exchange_rates (source, currency, quote, on_date, rate) VALUES
        ('ecb', 'EUR', 'USD', '2026-11-13', 1.1), ('ecb', 'EUR', 'USD', '2026-11-17', 1.2),
        ('ecb', 'EUR', 'GBP', '2026-11-13', 0.85),
        ('cbu', 'USD', 'UZS', '2026-11-13', 12000), ('cbu', 'EUR', 'UZS', '2026-11-13', 13200),
        ('cbu', 'GBP', 'UZS', '2026-11-13', 15000)
      """)

      :ok
    end

    defp rate(from, to, on) do
      %{rate: rate, source: source, on: day} = Sources.rate(from, to, on)
      {Decimal.to_float(Decimal.round(rate, 6)), source, day}
    end

    test "from the first source quoting both, by its latest rates by then" do
      assert rate("USD", "EUR", ~D[2026-11-16]) == {0.909091, "ecb", ~D[2026-11-13]}
      assert rate("EUR", "USD", ~D[2026-11-20]) == {1.2, "ecb", ~D[2026-11-17]}
      # Both through the euro, never mixed with the other bank.
      assert rate("GBP", "USD", ~D[2026-11-16]) == {1.294118, "ecb", ~D[2026-11-13]}
      # The ECB does not quote the sum.
      assert rate("USD", "UZS", ~D[2026-11-16]) == {12000.0, "cbu", ~D[2026-11-13]}
      assert rate("UZS", "EUR", ~D[2026-11-16]) == {0.000076, "cbu", ~D[2026-11-13]}
    end

    test "nothing before the first rate, nothing for a currency no source quotes" do
      assert Sources.rate("USD", "EUR", ~D[2026-11-01]) == nil
      assert Sources.rate("GEL", "UZS", ~D[2026-11-16]) == nil
    end
  end
end
