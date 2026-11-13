defmodule Networth.Ledger.Transaction do
  @moduledoc """
  A financial operation as the user sees it, with its ledger entries.

  `version` grows with every edit; an edit or deletion names the version it
  applies to. `exchange` holds the details of a currency exchange, nil for
  other types. `debts` says what it did to a debt with each person in it
  (`Networth.Ledger.Debts`).
  """

  alias Networth.Ledger.{Entry, Exchange}

  @type t :: %__MODULE__{
          id: String.t(),
          workspace_id: String.t(),
          type: String.t(),
          occurred_on: Date.t(),
          description: String.t() | nil,
          version: pos_integer(),
          idempotency_key: String.t() | nil,
          created_by: String.t(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t() | nil,
          entries: [Entry.t()],
          tag_ids: [String.t()],
          exchange: Exchange.t() | nil,
          debts: [map()]
        }

  defstruct [
    :id,
    :workspace_id,
    :type,
    :occurred_on,
    :description,
    :version,
    :idempotency_key,
    :created_by,
    :inserted_at,
    :updated_at,
    :exchange,
    entries: [],
    tag_ids: [],
    debts: []
  ]
end
