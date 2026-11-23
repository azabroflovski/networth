defmodule Networth.Rates.Order do
  @moduledoc """
  Which sources are asked for a pair, and in what order: the bank of the
  workspace's base currency first, so that all of one estimate is one
  bank's ("1 EUR" and "1 USD" in a workspace kept in sums both by the
  Central Bank of Uzbekistan, whichever currency it is shown in); then the
  bank of the currency it is valued in, then the bank of the currency
  valued, then the rest as listed. A currency's own bank sets the rate
  people there go by, and the others quote it only through their own
  currency.
  """

  alias Networth.Rates.Source

  @doc "`sources` in the order they are asked for one `from` in `to` in a workspace kept in `base`."
  @spec order(String.t(), String.t(), String.t() | nil, [Source.t()]) :: [Source.t()]
  def order(from, to, base, sources) do
    Enum.sort_by(sources, fn
      %{home: ^base} -> 0
      %{home: ^to} -> 1
      %{home: ^from} -> 2
      _ -> 3
    end)
  end
end
