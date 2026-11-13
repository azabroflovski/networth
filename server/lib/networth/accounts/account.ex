defmodule Networth.Accounts.Account do
  @moduledoc """
  A financial account. `kind` follows from `type` (asset, liability, or a
  system kind). `balance` is computed from ledger entries, in minor units and
  in the account's natural sign; it is nil where an account is loaded for
  posting rather than for display. A person account (`person`) belongs to a
  person (`person_id`), carries their name and is positive when they owe me,
  negative when I owe them.
  """

  @type t :: %__MODULE__{
          id: String.t(),
          workspace_id: String.t() | nil,
          name: String.t(),
          type: String.t(),
          kind: String.t(),
          currency: String.t(),
          person_id: String.t() | nil,
          description: String.t() | nil,
          archived_at: DateTime.t() | nil,
          inserted_at: DateTime.t() | nil,
          balance: integer() | nil
        }

  defstruct [
    :id,
    :workspace_id,
    :name,
    :type,
    :kind,
    :currency,
    :person_id,
    :description,
    :archived_at,
    :inserted_at,
    :balance
  ]
end
