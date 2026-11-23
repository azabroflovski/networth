defmodule Networth.Rates.ECB do
  @moduledoc """
  The European Central Bank's euro reference rates (data-api.ecb.europa.eu,
  series EXR): one euro in about 30 currencies, set on TARGET working days,
  any range of days per request, as CSV. The only module that knows the
  site.
  """

  @url "https://data-api.ecb.europa.eu/service/data/EXR/D..EUR.SP00.A"

  @doc """
  The rates set on the days of `days`, as the bank gives them: one euro in
  `quote`. Days it sets none (weekends, holidays) are simply absent.
  """
  def quotes(%Date.Range{first: first, last: last}) do
    options =
      [
        url: @url,
        params: [
          format: "csvdata",
          detail: "dataonly",
          startPeriod: Date.to_iso8601(first),
          endPeriod: Date.to_iso8601(last)
        ],
        receive_timeout: 30_000,
        retry: false,
        decode_body: false
      ] ++ Application.get_env(:networth, :ecb_req, [])

    case Req.get(options) do
      {:ok, %{status: 200, body: body}} -> parse(body)
      {:ok, %{status: status}} -> {:error, {:ecb_answered, status}}
      {:error, error} -> {:error, {:ecb_unreachable, Exception.message(error)}}
    end
  end

  # KEY,FREQ,CURRENCY,CURRENCY_DENOM,EXR_TYPE,EXR_SUFFIX,TIME_PERIOD,OBS_VALUE
  # EXR.D.USD.EUR.SP00.A,D,USD,EUR,SP00,A,2026-11-17,1.0989
  defp parse(""), do: {:ok, []}

  defp parse(csv) do
    [header | rows] = String.split(csv, ~r/\r?\n/, trim: true)
    columns = String.split(header, ",")
    at = &Enum.find_index(columns, fn name -> name == &1 end)
    [currency, date, value] = Enum.map(["CURRENCY", "TIME_PERIOD", "OBS_VALUE"], at)

    {:ok,
     for row <- rows,
         fields = String.split(row, ","),
         Enum.at(fields, value) not in [nil, "", "NaN"] do
       %{
         on: Date.from_iso8601!(Enum.at(fields, date)),
         currency: "EUR",
         quote: Enum.at(fields, currency),
         rate: Decimal.new(Enum.at(fields, value))
       }
     end}
  rescue
    error in [MatchError, ArgumentError, FunctionClauseError, Decimal.Error] ->
      {:error, {:ecb_unreadable, Exception.message(error)}}
  end
end
