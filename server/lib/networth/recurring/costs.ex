defmodule Networth.Recurring.Costs do
  @moduledoc """
  What the active templates with an amount add up to, paid (expense) and
  received (income) apart: per currency for a month, half a year and a
  year, and for each of them all of it in the base currency by today's
  rates (an estimate, `Rates.convert/4`). A template's year is its amount times how often it
  comes, rounded down; a month and half a year are parts of the year.
  Transfers move money between own accounts and count in neither.
  """

  alias Networth.{Rates, Recurring, Scope, Workspaces}

  @times %{"week" => 52, "month" => 12, "year" => 1}
  @parts [month: 12, half: 2, year: 1]

  def summary(%Scope{} = scope) do
    templates = for t <- Recurring.list(scope), t.amount && !t.paused_at, do: t
    base = Workspaces.get(scope).base_currency
    today = Workspaces.today(scope)

    {:ok,
     Map.new(["expense", "income"], fn type ->
       {String.to_atom(type),
        side(scope, Enum.filter(templates, &(&1.type == type)), base, today)}
     end)}
  end

  defp side(scope, templates, base, today) do
    currencies =
      templates
      |> Enum.group_by(& &1.currency, &div(&1.amount * @times[&1.unit], &1.every))
      |> Enum.map(fn {currency, years} -> parts(%{currency: currency}, Enum.sum(years)) end)
      |> Enum.sort_by(& &1.currency)

    totals =
      Map.new(@parts, fn {part, _} ->
        amounts = for c <- currencies, do: %{currency: c.currency, amount: Map.fetch!(c, part)}
        {part, Rates.convert(scope, amounts, base, today)}
      end)

    %{currencies: currencies, total: totals}
  end

  defp parts(row, year),
    do: Enum.reduce(@parts, row, fn {k, n}, row -> Map.put(row, k, div(year, n)) end)
end
