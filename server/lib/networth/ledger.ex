defmodule Networth.Ledger do
  @moduledoc """
  Double-entry ledger: posting financial operations, editing and deleting
  them, and reading their history. This module is the public API; the work is
  done by the modules in `ledger/`.

  A transaction is one user-level operation (an expense, a transfer, ...).
  It is stored as balanced ledger entries: in every currency the debits
  (positive amounts) equal the credits (negative amounts). Editing replaces
  the entries; every edit and deletion writes an activity event, which the
  database requires.

  Categories are carried by the entries on income/expense accounts, one entry
  per line, so an expense can be split across several categories.

  `create/2` is the single entry point for creating operations from any input
  channel (HTTP today, other adapters later). It accepts string-keyed params
  with amounts as decimal strings in major units.
  """

  alias Networth.Ledger.{Balance, Batch, Editing, History, Posting, Suggestion}

  @doc """
  Posts a new operation. Params by type:

    * expense / income: account_id and either amount + category_id (optional)
      or lines: [%{"amount" => ..., "category_id" => ...}, ...] for a split
    * transfer: from_account_id, to_account_id, amount (same currency)
    * exchange: from_account_id, from_amount, to_account_id, to_amount,
      optional fee (source currency, taken on top of from_amount) and
      fee_category_id

  Common: occurred_on (ISO date, default today in the workspace timezone),
  description, tag_ids, idempotency_key, and id (a client-generated UUIDv7;
  `{:error, :id_taken}` if it already exists).

  Repeating a request with the same idempotency_key returns the originally
  posted transaction; reusing the key with different params returns
  `{:error, :idempotency_key_reused}`.
  """
  defdelegate create(scope, params), to: Posting

  @doc """
  Posts up to 100 operations from `"transactions"` (each as for `create/2`)
  in one database transaction: all or none. Validation errors of all items
  come at once, keyed `transactions.<index>.<field>`. Items with an
  idempotency_key already posted are returned as they are, so a retried batch
  posts nothing twice.
  """
  defdelegate create_many(scope, params), to: Batch

  @doc false
  # Used by Accounts.create/2. `amount` is in the account's natural sign.
  defdelegate post_opening_balance(scope, account, amount, occurred_on), to: Posting

  @doc """
  Sets an account's balance (natural sign, decimal string `balance`), the
  one it shows, operations dated later included. The difference is posted today as an `adjustment` to an equity
  account, outside income and expense; with `category_id`, as an expense or
  income in it instead. `note` becomes the operation's description. Returns
  `%{account: ..., transaction: nil | ...}`; the same balance again posts
  nothing.
  """
  defdelegate set_balance(scope, account_id, params), to: Balance

  @doc """
  Edits a transaction. `version` is required; a concurrent edit returns
  `{:error, :stale}`. Without `type` only description, occurred_on and
  tag_ids change; with `type` the money is replaced as well, its fields given
  as for `create/2`. Archived accounts and categories already in the operation
  may stay. An opening balance changes only its amount (`type`
  "opening_balance", `amount` in the account's natural sign); a
  balance correction keeps its money and date.
  """
  defdelegate update(scope, id, params), to: Editing

  @doc "Deletes a transaction (`version` required); the activity event keeps a snapshot."
  defdelegate delete(scope, id, params), to: Editing

  @doc "Moves an operation from one account to another of the same currency and kind; see `Networth.Ledger.Editing.move_to_account/4`."
  defdelegate move_to_account(scope, id, from_id, to_id), to: Editing

  @doc "A transaction with its entries, tag ids and exchange details."
  defdelegate get(scope, id), to: History

  @doc """
  Lists transactions, newest first (by occurred_on, then id). Filters: account_id,
  person_id (any of the person's accounts, in every currency), category_id (any line in it or its subcategories), tag_id, type, from, to.
  Paginated by `limit` and `cursor`: pass the returned `next_cursor` to get
  the next page; it is nil on the last page.
  """
  defdelegate list(scope, params \\ %{}), to: History

  @doc "What an expense or income with this description is likely to be, and from which accounts; see `Networth.Ledger.Suggestion.suggest/2`."
  defdelegate suggest(scope, params), to: Suggestion

  @doc "How many operations `list` would find with the same filters, and what they spent and brought in per currency."
  defdelegate totals(scope, params \\ %{}), to: History
end
