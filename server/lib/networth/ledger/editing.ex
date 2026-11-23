defmodule Networth.Ledger.Editing do
  @moduledoc """
  Editing and deleting a posted transaction.

  Every change names the version it applies to and writes an activity event
  in the same database transaction; the database rejects a change of a
  transaction without one (`require_transaction_event`).
  """

  alias Networth.{Accounts, Activity, DB, Params, Scope, Tags}
  alias Networth.Ledger.{History, Posting}

  @money_fields ~w(account_id from_account_id to_account_id amount from_amount to_amount lines
                   category_id fee fee_category_id)
  @max_version 2_147_483_647

  @doc """
  Without `type` only description, occurred_on and tag_ids change. With `type`
  the money is replaced as a whole, its fields given as for `create/2`.
  Description, occurred_on and tag_ids not given keep their current values.
  """
  def update(%Scope{} = scope, id, params) do
    with {:ok, current} <- History.get(scope, id),
         {:ok, version} <- version(params),
         {:ok, attrs} <- attrs(scope, current, params),
         {:ok, money} <- money(scope, current, params) do
      DB.transaction(fn ->
        lock(scope, current.id, version)
        changed = apply_changes(scope, current, attrs, money)

        if changed do
          {:ok, updated} = History.get(scope, current.id)
          before = History.summary(current)
          after_ = History.summary(updated)

          Activity.record(scope, "transaction.updated", "transaction", current.id,
            changes: Activity.diff(before, after_, Map.keys(after_)),
            data: after_
          )

          updated
        else
          current
        end
      end)
    end
  end

  @doc "Deletes a transaction; the event keeps a snapshot to restore it from."
  def delete(%Scope{} = scope, id, params) do
    with {:ok, current} <- History.get(scope, id),
         {:ok, version} <- version(params) do
      DB.transaction(fn ->
        lock(scope, current.id, version)
        delete_locked(scope, current)
      end)
      |> case do
        {:ok, :ok} -> :ok
        error -> error
      end
    end
  end

  # The deletion itself, the row locked: the event keeps a snapshot.
  defp delete_locked(scope, current) do
    Activity.record(scope, "transaction.deleted", "transaction", current.id,
      data: History.snapshot(current)
    )

    for table <- ~w(transaction_tags exchanges ledger_entries) do
      DB.query!("DELETE FROM #{table} WHERE transaction_id = $1", [current.id])
    end

    DB.query!("DELETE FROM transactions WHERE id = $1", [current.id])
    :ok
  end

  @doc """
  Moves an operation from account `from` to account `to` (same currency and
  kind): an edit like any other, its entries and exchange details written
  anew with `to` in place of `from`, the version bumped, an event logged. An
  operation between the two would become a move within one account: it is
  deleted instead, also logged. Returns `{:ok, :moved | :deleted}`.
  """
  def move_to_account(%Scope{} = scope, id, from_id, to_id) do
    with {:ok, current} <- History.get(scope, id) do
      DB.transact(fn ->
        lock(scope, current.id, current.version)

        rows =
          DB.all(
            """
            SELECT account_id, currency, account_kind, amount, category_id
            FROM ledger_entries WHERE transaction_id = $1
            """,
            [current.id]
          )

        between = Enum.any?(rows, &(&1.account_id == to_id))

        if between do
          :ok = delete_locked(scope, current)
          {:ok, :deleted}
        else
          swap = &if(&1 == from_id, do: to_id, else: &1)
          entries = Enum.map(rows, &%{&1 | account_id: swap.(&1.account_id)})
          DB.query!("DELETE FROM exchanges WHERE transaction_id = $1", [current.id])
          DB.query!("DELETE FROM ledger_entries WHERE transaction_id = $1", [current.id])

          Posting.insert_money(scope, current.id, %{
            entries: entries,
            exchange: moved_exchange(current.exchange, swap)
          })

          DB.query!(
            "UPDATE transactions SET version = version + 1, updated_at = now() WHERE id = $1",
            [current.id]
          )

          {:ok, updated} = History.get(scope, current.id)
          before = History.summary(current)
          after_ = History.summary(updated)

          Activity.record(scope, "transaction.updated", "transaction", current.id,
            changes: Activity.diff(before, after_, Map.keys(after_)),
            data: after_
          )

          {:ok, :moved}
        end
      end)
    end
  end

  # The exchange details as `Posting.insert_money/3` takes them.
  defp moved_exchange(nil, _swap), do: nil

  defp moved_exchange(x, swap) do
    %{
      from: %{id: swap.(x.from_account_id), currency: x.from_currency},
      to: %{id: swap.(x.to_account_id), currency: x.to_currency},
      from_amount: x.from_amount,
      to_amount: x.to_amount,
      rate: x.rate,
      fee_amount: x.fee_amount
    }
  end

  defp version(params) do
    if Map.has_key?(params, "version"),
      do: Params.integer(params, "version", nil, 1, @max_version),
      else: Params.invalid("version", :required)
  end

  # A concurrent edit bumped the version: the client must reload.
  defp lock(scope, id, version) do
    row =
      DB.one(
        "SELECT version FROM transactions WHERE id = $1 AND workspace_id = $2 FOR UPDATE",
        [id, scope.workspace_id]
      )

    cond do
      is_nil(row) -> DB.rollback(:not_found)
      row.version != version -> DB.rollback(:stale)
      true -> :ok
    end
  end

  defp attrs(scope, current, params) do
    with {:ok, attrs} <-
           Params.all(
             occurred_on: Params.date(params, "occurred_on", current.occurred_on),
             description: description(params, current),
             tag_ids: tag_ids(params, current)
           ),
         :ok <- Tags.validate_ids(scope, attrs.tag_ids),
         :ok <- same_date(current, attrs.occurred_on) do
      {:ok, attrs}
    end
  end

  # A balance correction is the difference to the balance found on its date: on
  # another date it would be wrong.
  defp same_date(%{type: "adjustment", occurred_on: on}, new) when new != on,
    do: Params.invalid("occurred_on", :immutable)

  defp same_date(_current, _new), do: :ok

  # An explicit null or blank string clears the description.
  defp description(params, current) do
    if Map.has_key?(params, "description"),
      do: Params.string(params, "description", max: 500),
      else: {:ok, current.description}
  end

  defp tag_ids(params, current) do
    if Map.has_key?(params, "tag_ids"),
      do: Params.ids(params, "tag_ids"),
      else: {:ok, current.tag_ids}
  end

  # nil keeps the current entries; otherwise the new entries and exchange.
  defp money(scope, current, params) do
    cond do
      Map.has_key?(params, "type") ->
        with {:ok, type} <-
               Params.one_of(params, "type", ["opening_balance" | Posting.postable_types()],
                 required: true
               ),
             :ok <- editable_type(current, type) do
          if type == "opening_balance",
            do: opening(scope, current, params),
            else: postable(scope, current, type, params)
        end

      field = Enum.find(@money_fields, &Map.has_key?(params, &1)) ->
        Params.invalid(field, :requires_type)

      true ->
        {:ok, nil}
    end
  end

  # A debt is edited in its form (transfer, expense…) and classified again.
  # An opening balance stays one, of its own account: only its amount
  # changes. A reconciliation keeps its money: it is the difference to the
  # balance found on a date, and a new reconciliation corrects it.
  defp editable_type(%{type: "opening_balance"}, "opening_balance"), do: :ok

  defp editable_type(current, type) do
    if current.type in ["debt" | Posting.postable_types()] and type in Posting.postable_types(),
      do: :ok,
      else: Params.invalid("type", :immutable)
  end

  defp opening(scope, current, params) do
    own = Enum.find(current.entries, &(&1.account_type != "opening_balance"))
    {:ok, account} = Accounts.get(scope, own.account_id)

    case Params.amount(params, "amount", account.currency, required: true) do
      {:ok, 0} ->
        Params.invalid("amount", :not_positive)

      {:ok, amount} ->
        {:ok,
         %{type: "opening_balance", entries: Posting.opening_entries(scope, account, amount)}}

      error ->
        error
    end
  end

  defp postable(scope, current, type, params) do
    keep =
      MapSet.new(
        Enum.map(current.entries, & &1.account_id) ++
          Enum.flat_map(current.entries, &List.wrap(&1.category_id))
      )

    Posting.build(type, scope, params, keep)
  end

  # Writes what differs; returns whether anything did.
  defp apply_changes(scope, current, attrs, money) do
    money_changed = money != nil and money_changed?(current, money)

    fields_changed =
      attrs.occurred_on != current.occurred_on or attrs.description != current.description or
        (money_changed and money.type != current.type)

    tags_changed = Enum.sort(attrs.tag_ids) != Enum.sort(current.tag_ids)

    if money_changed do
      DB.query!("DELETE FROM exchanges WHERE transaction_id = $1", [current.id])
      DB.query!("DELETE FROM ledger_entries WHERE transaction_id = $1", [current.id])
      Posting.insert_money(scope, current.id, money)
    end

    if tags_changed do
      DB.query!("DELETE FROM transaction_tags WHERE transaction_id = $1", [current.id])
      Posting.insert_tags(scope, current.id, attrs.tag_ids)
    end

    changed = money_changed or fields_changed or tags_changed

    if changed do
      DB.query!(
        """
        UPDATE transactions
        SET type = $2, occurred_on = $3, description = $4, version = version + 1,
          updated_at = now()
        WHERE id = $1
        """,
        [
          current.id,
          if(money_changed, do: money.type, else: current.type),
          attrs.occurred_on,
          attrs.description
        ]
      )
    end

    changed
  end

  defp money_changed?(current, money) do
    old =
      current.entries
      |> Enum.map(&{&1.account_id, &1.amount, &1.category_id})
      |> Enum.sort()

    new =
      money.entries
      |> Enum.map(&{&1.account_id, &1.amount, &1.category_id})
      |> Enum.sort()

    money.type != current.type or old != new or
      exchange_changed?(current.exchange, money[:exchange])
  end

  defp exchange_changed?(nil, nil), do: false

  defp exchange_changed?(%{} = old, %{} = new) do
    {old.from_account_id, old.from_amount, old.to_account_id, old.to_amount, old.fee_amount} !=
      {new.from.id, new.from_amount, new.to.id, new.to_amount, new.fee_amount}
  end

  defp exchange_changed?(_, _), do: true
end
