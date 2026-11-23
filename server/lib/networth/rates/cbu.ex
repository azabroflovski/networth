defmodule Networth.Rates.CBU do
  @moduledoc """
  The Central Bank of Uzbekistan's rates
  (cbu.uz/ru/arkhiv-kursov-valyut/veb-masteram): every currency it sets, in
  UZS, a day per request. The only module that knows the site.
  """

  @url "https://cbu.uz/ru/arkhiv-kursov-valyut/json/all/"

  @doc """
  The rates in force on each day of `days`, as the bank gives them: one
  `currency` in UZS, the nominal divided out ("10 IDR = 6.59 UZS" is 0.659),
  `on` the day they were set (a weekend gives the last working day's).
  """
  def quotes(%Date.Range{} = days) do
    Enum.reduce_while(days, {:ok, []}, fn day, {:ok, done} ->
      case day(day) do
        {:ok, quotes} -> {:cont, {:ok, done ++ quotes}}
        error -> {:halt, error}
      end
    end)
  end

  defp day(date) do
    options =
      [url: @url <> Date.to_iso8601(date) <> "/", receive_timeout: 15_000, retry: false] ++
        Application.get_env(:networth, :cbu_req, [])

    case Req.get(options) do
      {:ok, %{status: 200, body: [_ | _] = body}} -> parse(body)
      {:ok, %{status: status}} -> {:error, {:cbu_answered, status}}
      {:error, error} -> {:error, {:cbu_unreachable, Exception.message(error)}}
    end
  end

  defp parse(entries) do
    with [%{"Date" => day} | _] <- entries,
         [d, m, y] <- String.split(day, "."),
         {:ok, on} <- Date.new(String.to_integer(y), String.to_integer(m), String.to_integer(d)) do
      {:ok,
       for %{"Ccy" => code, "Nominal" => nominal, "Rate" => rate} <- entries do
         rate = Decimal.div(Decimal.new(rate), Decimal.new(nominal))
         %{on: on, currency: code, quote: "UZS", rate: rate}
       end}
    else
      _ -> {:error, :cbu_unreadable}
    end
  rescue
    error in [Decimal.Error, ArgumentError] ->
      {:error, {:cbu_unreadable, Exception.message(error)}}
  end
end
