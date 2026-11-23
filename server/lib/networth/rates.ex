defmodule Networth.Rates do
  @moduledoc """
  Exchange rates, for estimating amounts in other currencies in one; never
  part of the ledger. A rate is a pair (`Rates.Rate`): one unit of a
  currency is worth so much of another, from a day on.

  A workspace's rate of a pair on a day (`rate/4`) is its own, if one holds
  then (`Rates.Custom`), else the sources' (`Rates.Sources`): the bank of
  its base currency first, then of either currency, then the others
  (`Rates.Order`). Estimates add amounts up in one currency by them, whole
  units, each currency a part: of one day (`convert/4`, `estimate/2` for
  groups a client added up), of many days (`convert_days/3`), or row by row
  (`convert_each/4`, for reports).
  """

  alias Networth.{Currencies, DB, Params, Scope, Workspaces}
  alias Networth.Rates.{Custom, Rate, Sources}

  defdelegate fetch(args), to: Sources
  defdelegate sources, to: Sources, as: :list
  defdelegate source_rates(name), to: Sources, as: :latest
  defdelegate set_custom(scope, params), to: Custom, as: :set
  defdelegate clear_custom(scope, currency, against), to: Custom, as: :clear

  @doc "One `from` in `to` for the workspace on `on`; nil when nothing gives one."
  def rate(%Scope{} = scope, from, to, %Date{} = on), do: rate(scope, base(scope), from, to, on)

  defp rate(%Scope{}, _base, same, same, on),
    do: %Rate{from: same, to: same, rate: Decimal.new(1), source: nil, on: on}

  defp rate(%Scope{} = scope, base, from, to, %Date{} = on),
    do: Custom.rate(scope, from, to, on) || Sources.rate(from, to, on, base)

  defp base(scope), do: Workspaces.get(scope).base_currency

  @doc """
  `amounts` (`%{currency:, amount:}`, minor units) added up in `to` by the
  workspace's rates on `on`, an estimate. `parts`, each currency's: its
  `amount`, `converted` into `to` in whole units (half to even: its cents
  would be a precision it does not have), nil without a rate, and the `rate`
  used (nil for `to` itself); `amount`, the converted parts added up, so
  they agree as shown; `missing`, the currencies left out; `rates`, the
  rates used.
  """
  def convert(%Scope{} = scope, amounts, to, %Date{} = on) do
    base = base(scope)

    parts =
      amounts
      |> Enum.group_by(& &1.currency, & &1.amount)
      |> Enum.map(fn {currency, minors} -> {currency, Enum.sum(minors)} end)
      |> Enum.reject(fn {_, minor} -> minor == 0 end)
      |> Enum.sort_by(&part_order(&1, to))
      |> Enum.map(fn {currency, minor} ->
        rate = rate(scope, base, currency, to, on)

        %{
          currency: currency,
          amount: minor,
          converted: rate && exchange(minor, rate),
          rate: if(rate && rate.source, do: rate)
        }
      end)

    %{
      currency: to,
      amount: parts |> Enum.map(&(&1.converted || 0)) |> Enum.sum(),
      missing: for(%{converted: nil, currency: c} <- parts, do: c),
      rates: for(%{rate: %Rate{} = r} <- parts, do: r),
      parts: parts
    }
  end

  @doc """
  Amounts of different days (`%{currency:, on:, amount:}`) added up in `to`,
  each day by its own rate: a `convert/4` result whose parts have no one
  `rate`. A currency without a rate on any of its days is left out, whole.
  """
  def convert_days(%Scope{} = scope, rows, to) do
    %{rows: converted, missing: missing, rates: rates} = convert_each(scope, rows, [:amount], to)

    sums = fn rows, currency_of ->
      rows
      |> Enum.group_by(currency_of, & &1.amount)
      |> Map.new(fn {currency, amounts} -> {currency, Enum.sum(amounts)} end)
    end

    in_to = sums.(converted, & &1.converted_from)

    parts =
      for {currency, minor} <- Enum.sort_by(sums.(rows, & &1.currency), &part_order(&1, to)),
          minor != 0 do
        converted = if currency in missing, do: nil, else: Map.get(in_to, currency, 0)
        %{currency: currency, amount: minor, converted: converted, rate: nil}
      end

    %{
      currency: to,
      amount: parts |> Enum.map(&(&1.converted || 0)) |> Enum.sum(),
      missing: for(%{converted: nil, currency: c} <- parts, do: c),
      rates: rates,
      parts: parts
    }
  end

  # `to` itself first, then the others by code.
  defp part_order({currency, _}, to), do: {currency != to, currency}

  @doc """
  Amounts of different days, each in `to` by the workspace's rate of its own
  day: `rows` with `:currency`, `:on` and the `fields` to convert (minor
  units), back with `currency: to` (and `converted_from`, the currency they
  were in) and each field rounded on its own to whole units (half to even),
  so they add up as shown. A row whose currency has no rate that
  day is left out, its currency in `missing`; `rates`, the latest rate used
  of each currency.
  """
  def convert_each(%Scope{} = scope, rows, fields, to) do
    base = base(scope)

    found =
      for {currency, on} <- rows |> Enum.map(&{&1.currency, &1.on}) |> Enum.uniq(),
          into: %{},
          do: {{currency, on}, rate(scope, base, currency, to, on)}

    converted =
      for row <- rows, %Rate{} = r <- [found[{row.currency, row.on}]] do
        changes = for field <- fields, do: {field, exchange(Map.fetch!(row, field), r)}

        row
        |> Map.merge(Map.new(changes))
        |> Map.merge(%{currency: to, converted_from: row.currency})
      end

    used = for {_, %Rate{source: source} = r} <- found, source != nil, do: r

    %{
      rows: converted,
      missing: for({{currency, _}, nil} <- found, do: currency) |> Enum.uniq() |> Enum.sort(),
      rates:
        used
        |> Enum.group_by(& &1.from)
        |> Enum.map(fn {_, rates} -> Enum.max_by(rates, & &1.on, Date) end)
        |> Enum.sort_by(& &1.from)
    }
  end

  @max_groups 200

  @doc """
  Groups of amounts a client added up itself (an operations day: "−280 000
  UZS, −22.99 USD"), each estimated in one currency (`"in"`, default the
  base) by the rates of its day, as `convert/4`, in the order given:
  `%{"groups" => [%{"on" => "2026-11-18", "amounts" => [%{"currency" =>
  "UZS", "amount" => "-280000"}]}]}`.
  """
  def estimate(%Scope{} = scope, params) do
    to_param = if Map.has_key?(params, "in"), do: Params.currency(params, "in"), else: {:ok, nil}

    with {:ok, to} <- to_param,
         {:ok, groups} <- groups(params) do
      to = to || base(scope)
      {:ok, for({on, amounts} <- groups, do: convert(scope, amounts, to, on))}
    end
  end

  # Every group well formed, or none taken.
  defp groups(%{"groups" => groups}) when is_list(groups) and length(groups) <= @max_groups do
    parsed = Enum.map(groups, &group/1)

    if Enum.all?(parsed, &match?({:ok, _}, &1)),
      do: {:ok, for({:ok, group} <- parsed, do: group)},
      else: Params.invalid("groups", :invalid_groups, %{max: @max_groups})
  end

  defp groups(%{"groups" => _}),
    do: Params.invalid("groups", :invalid_groups, %{max: @max_groups})

  defp groups(_), do: Params.invalid("groups", :required)

  defp group(%{"amounts" => amounts} = group) when is_list(amounts) do
    parsed = Enum.map(amounts, &amount/1)

    with {:ok, %Date{} = on} <- Params.date(group, "on", nil),
         true <- Enum.all?(parsed, &match?({:ok, _}, &1)) do
      {:ok, {on, for({:ok, amount} <- parsed, do: amount)}}
    else
      _ -> :error
    end
  end

  defp group(_), do: :error

  defp amount(%{} = amount) do
    with {:ok, currency} <- Params.currency(amount, "currency"),
         {:ok, minor} when is_integer(minor) <- Params.amount(amount, "amount", currency) do
      {:ok, %{currency: currency, amount: minor}}
    end
  end

  defp amount(_), do: :error

  defp exchange(minor, %Rate{} = r),
    do: minor |> major(r.from) |> Decimal.mult(r.rate) |> minor(r.to)

  # Whole units of `currency`, in its minor units.
  defp minor(major, currency),
    do:
      major
      |> Decimal.round(0, :half_even)
      |> Decimal.mult(scale(currency))
      |> Decimal.to_integer()

  defp major(minor, currency), do: Decimal.div(minor, scale(currency))
  defp scale(currency), do: Decimal.new(1, 1, Currencies.exponent!(currency))

  @doc """
  The workspace's currencies for its settings: its base currency and, for
  each other one it has open accounts in (most accounts first), its rate
  against the base today, or nil.
  """
  def overview(%Scope{} = scope) do
    %{base_currency: base} = Workspaces.get(scope)
    today = Workspaces.today(scope)

    currencies =
      for currency <- account_currencies(scope), currency != base do
        %{currency: currency, rate: rate(scope, base, currency, base, today)}
      end

    {:ok, %{base_currency: base, currencies: currencies}}
  end

  defp account_currencies(scope) do
    """
    SELECT currency FROM accounts WHERE workspace_id = $1 AND NOT system AND archived_at IS NULL
    GROUP BY currency ORDER BY count(*) DESC, currency
    """
    |> DB.all([scope.workspace_id])
    |> Enum.map(& &1.currency)
  end
end
