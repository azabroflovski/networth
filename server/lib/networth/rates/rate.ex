defmodule Networth.Rates.Rate do
  @moduledoc """
  A rate: one unit of `from` is worth `rate` units of `to`, by `source`
  (`"custom"`, `"ecb"`, `"cbu"`; nil for a currency in itself), set on
  `on`. Exact (`Decimal`): a ratio, not money.
  """

  @type t :: %__MODULE__{
          from: String.t(),
          to: String.t(),
          rate: Decimal.t(),
          source: String.t() | nil,
          on: Date.t()
        }

  @enforce_keys [:from, :to, :rate, :source, :on]
  defstruct [:from, :to, :rate, :source, :on]

  @doc "The same rate the other way round."
  def invert(%__MODULE__{} = r), do: %{r | from: r.to, to: r.from, rate: Decimal.div(1, r.rate)}

  @doc """
  The rate the way people say it, whichever way it was asked: one unit of
  the dearer currency in the cheaper ("1 USD = 12 010 UZS", not "1 UZS =
  0.0000833 USD"), so `rate` is at least 1.
  """
  def said(%__MODULE__{} = r), do: if(Decimal.lt?(r.rate, 1), do: invert(r), else: r)

  @doc "A decimal string, never in exponent form, at most 10 decimals: \"12010.45\"."
  def plain(%Decimal{} = rate),
    do: rate |> Decimal.round(10) |> Decimal.normalize() |> Decimal.to_string(:normal)
end
