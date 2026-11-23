defmodule Networth.Rates.Sources do
  @moduledoc """
  The sources' rates (`Rates.Source`), kept as each gives them (table
  `exchange_rates`) and fetched by the hourly `rates.fetch` job. A pair is
  taken whole from the first source, in `Rates.Order`, that quotes both
  currencies, each through its home currency, so one source's rates are
  never mixed with another's.

  A source is asked for what it is missing, back to the start of the net
  worth's history: one asked for a range of days (the ECB), in one request
  from its latest day on; one asked a day per request (the bank of
  Uzbekistan), for today and, back in time, month ends only (a day without
  its rate takes the latest before it).
  """

  alias Networth.DB
  alias Networth.Rates.{Order, Rate, Source}

  # As far back as the net worth's history goes.
  @history_months 12

  @doc """
  The `rates.fetch` job: what each source is missing. A source that fails
  does not keep the others from being fetched; the job fails then, to be
  retried, with what was fetched kept.
  """
  def fetch(_args \\ %{}) do
    results = for source <- Source.all(), do: {source.name, fetch_source(source)}
    errors = for {name, {:error, reason}} <- results, into: %{}, do: {name, reason}
    fetched = for {name, {:ok, days}} <- results, into: %{}, do: {name, days}

    if errors == %{},
      do: {:ok, %{"fetched" => fetched}},
      else: {:error, %{fetched: fetched, failed: errors}}
  end

  defp fetch_source(%{asks: :range} = source) do
    today = today(source)
    first = start(today)

    case latest_day(source.name) do
      ^today ->
        {:ok, 0}

      latest ->
        from = if latest && Date.after?(latest, first), do: Date.add(latest, 1), else: first

        with {:ok, quotes} <- source.module.quotes(Date.range(from, today)) do
          store(source.name, quotes)
          {:ok, quotes |> Enum.map(& &1.on) |> Enum.uniq() |> length()}
        end
    end
  end

  defp fetch_source(%{asks: :days} = source) do
    today = today(source)
    have = days(source.name)

    month_ends =
      for back <- 1..@history_months do
        today |> Date.beginning_of_month() |> Date.shift(month: -back) |> Date.end_of_month()
      end

    # Today unless its rates are here; a month end unless rates set in its
    # last week are (none are set on weekends and holidays).
    wanted =
      Enum.reject([today | month_ends], fn day ->
        if day == today, do: day in have, else: Enum.any?(have, &(Date.diff(day, &1) in 0..6))
      end)

    Enum.reduce_while(wanted, {:ok, 0}, fn day, {:ok, done} ->
      case source.module.quotes(Date.range(day, day)) do
        {:ok, quotes} ->
          store(source.name, quotes)
          {:cont, {:ok, done + 1}}

        error ->
          {:halt, error}
      end
    end)
  end

  defp today(source),
    do: DB.one("SELECT (now() AT TIME ZONE $1)::date AS today", [source.timezone]).today

  defp start(today), do: today |> Date.beginning_of_month() |> Date.shift(month: -@history_months)

  defp latest_day(name),
    do: DB.one("SELECT max(on_date) AS day FROM exchange_rates WHERE source = $1", [name]).day

  defp days(name) do
    DB.one(
      "SELECT coalesce(array_agg(DISTINCT on_date), '{}') AS days FROM exchange_rates WHERE source = $1",
      [name]
    ).days
  end

  # Only pairs of currencies the app knows; a source's others are left out.
  defp store(_name, []), do: :ok

  defp store(name, quotes) do
    columns =
      for key <- [:on, :currency, :quote, :rate], do: Enum.map(quotes, &Map.fetch!(&1, key))

    DB.query!(
      """
      INSERT INTO exchange_rates (source, on_date, currency, quote, rate)
      SELECT $1, q.on_date, q.currency, q.quote, q.rate
      FROM unnest($2::date[], $3::text[], $4::text[], $5::numeric[]) AS q(on_date, currency, quote, rate)
      WHERE q.currency IN (SELECT code FROM currencies) AND q.quote IN (SELECT code FROM currencies)
      ON CONFLICT (source, currency, quote, on_date)
        DO UPDATE SET rate = excluded.rate, fetched_at = now()
      """,
      [name | columns]
    )

    :ok
  end

  @doc """
  Every source with the latest day it has rates for and when they were last
  fetched (both nil before its first fetch).
  """
  def list, do: Enum.map(Source.all(), &summary/1)

  defp summary(source) do
    %{on: on, updated_at: updated_at} =
      DB.one(
        "SELECT max(on_date) AS on, max(fetched_at) AS updated_at FROM exchange_rates WHERE source = $1",
        [source.name]
      )

    %{name: source.name, home: source.home, on: on, updated_at: updated_at}
  end

  @doc """
  A source's latest rate of each currency, as it gives them ("1 USD =
  12 010.45 UZS", "1 EUR = 1.0542 USD"), by the other currency's code.
  """
  def latest(name) do
    case Enum.find(Source.all(), &(&1.name == name)) do
      nil ->
        {:error, :not_found}

      source ->
        rates =
          """
          SELECT DISTINCT ON (currency, quote) currency, quote, rate, on_date
          FROM exchange_rates WHERE source = $1
          ORDER BY currency, quote, on_date DESC
          """
          |> DB.all([name])
          |> Enum.map(
            &%Rate{from: &1.currency, to: &1.quote, rate: &1.rate, source: name, on: &1.on_date}
          )
          |> Enum.sort_by(&if(&1.from == source.home, do: &1.to, else: &1.from))

        {:ok, source |> summary() |> Map.put(:rates, rates)}
    end
  end

  @doc """
  One `from` in `to` on `on` by the first source quoting both, in
  `Rates.Order` for a workspace kept in `base`, each by its latest rate set
  by then; the rate's day is the
  older of the two. Nil when no source quotes both.
  """
  def rate(from, to, %Date{} = on, base \\ nil) do
    Order.order(from, to, base, Source.all())
    |> Enum.find_value(fn source ->
      with %{rate: f, on: f_on} <- in_home(source, from, on),
           %{rate: t, on: t_on} <- in_home(source, to, on) do
        %Rate{
          from: from,
          to: to,
          rate: Decimal.div(f, t),
          source: source.name,
          on: Enum.min([f_on, t_on], Date)
        }
      end
    end)
  end

  # One `currency` in the source's home currency, whichever way round it
  # quotes it.
  defp in_home(%{home: home}, home, on), do: %{rate: Decimal.new(1), on: on}

  defp in_home(source, currency, on) do
    row =
      DB.one(
        """
        SELECT currency, rate, on_date FROM exchange_rates
        WHERE source = $1 AND on_date <= $4
          AND ((currency = $2 AND quote = $3) OR (currency = $3 AND quote = $2))
        ORDER BY on_date DESC LIMIT 1
        """,
        [source.name, currency, source.home, on]
      )

    row &&
      %{
        rate: if(row.currency == currency, do: row.rate, else: Decimal.div(1, row.rate)),
        on: row.on_date
      }
  end
end
