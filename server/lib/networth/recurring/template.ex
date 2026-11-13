defmodule Networth.Recurring.Template do
  @moduledoc """
  A repeating operation: what to post and when. `last_due_on` is the latest
  date already paid or skipped (`last_skipped`); the dates after it are due.
  """

  @type t :: %__MODULE__{
          id: String.t(),
          workspace_id: String.t(),
          type: String.t(),
          account_id: String.t(),
          to_account_id: String.t() | nil,
          currency: String.t(),
          category_id: String.t() | nil,
          amount: integer() | nil,
          description: String.t() | nil,
          unit: String.t(),
          every: pos_integer(),
          anchor_on: Date.t(),
          auto: boolean(),
          paused_at: DateTime.t() | nil,
          version: pos_integer(),
          created_by: String.t(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t() | nil,
          last_due_on: Date.t() | nil,
          last_skipped: boolean() | nil
        }

  defstruct [
    :id,
    :workspace_id,
    :type,
    :account_id,
    :to_account_id,
    :currency,
    :category_id,
    :amount,
    :description,
    :unit,
    :every,
    :anchor_on,
    :auto,
    :paused_at,
    :version,
    :created_by,
    :inserted_at,
    :updated_at,
    :last_due_on,
    :last_skipped
  ]
end
