defmodule Networth.Rates.Source do
  @moduledoc """
  A source of exchange rates: an integration that loads rates of other
  currencies against its `home` one (a central bank's, against the currency
  it issues), kept as it gives them in table `exchange_rates` under `name`. `module` is its client
  (`quotes(%Date.Range{})`); `asks` how it is asked, `:range` (many days per
  request) or `:days` (one); `timezone` where its days are.

  A new source is a client module and a line in `all/0` (and its name in the
  table's check).
  """

  alias Networth.Rates.{CBU, ECB}

  @type t :: %__MODULE__{
          name: String.t(),
          home: String.t(),
          module: module(),
          asks: :range | :days,
          timezone: String.t()
        }

  @enforce_keys [:name, :home, :module, :asks, :timezone]
  defstruct [:name, :home, :module, :asks, :timezone]

  @doc "Every source, the ECB first: the reference for currencies without their own bank here."
  def all do
    [
      %__MODULE__{
        name: "ecb",
        home: "EUR",
        module: ECB,
        asks: :range,
        timezone: "Europe/Berlin"
      },
      %__MODULE__{
        name: "cbu",
        home: "UZS",
        module: CBU,
        asks: :days,
        timezone: "Asia/Tashkent"
      }
    ]
  end
end
