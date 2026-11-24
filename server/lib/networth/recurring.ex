defmodule Networth.Recurring do
  @moduledoc """
  Repeating operations: subscriptions, rent, salary, a monthly transfer to
  savings. A template holds what to post and a schedule; it writes nothing to
  the ledger. Paying a due date posts an ordinary transaction through
  `Ledger.create/2` and records the payment, so a date is paid at most once
  (the database enforces it). Skipping a date records it without a
  transaction.

  Dates follow the schedule from `anchor_on`; the ones after the latest paid
  or skipped date are due, oldest first. A template with `auto` is paid by
  `post_auto/1` on its dates.
  """

  require Logger

  alias Networth.{Accounts, Activity, Categories, DB, Ledger, Money, Params, Scope, Workspaces}
  alias Networth.Recurring.{Costs, Template}

  @types ~w(expense income transfer)
  @units ~w(week month year)
  @max_due 12

  @select """
  SELECT r.id, r.workspace_id, r.type, r.account_id, r.to_account_id, r.currency,
    r.category_id, r.amount, r.description, r.unit, r.every, r.anchor_on, r.auto,
    r.paused_at, r.version, r.created_by, r.inserted_at, r.updated_at,
    (SELECT max(p.due_on) FROM recurring_payments p WHERE p.recurring_id = r.id) AS last_due_on,
    (SELECT p.transaction_id IS NULL FROM recurring_payments p WHERE p.recurring_id = r.id
     ORDER BY p.due_on DESC LIMIT 1) AS last_skipped
  FROM recurring r
  """

  defdelegate costs(scope), to: Costs, as: :summary

  def list(%Scope{} = scope) do
    DB.all(
      @select <> " WHERE r.workspace_id = $1 ORDER BY r.paused_at NULLS FIRST, r.id",
      [scope.workspace_id],
      Template
    )
  end

  @doc "Templates that take money from or bring it to the account."
  def of_account(%Scope{} = scope, account_id) do
    DB.all(
      @select <>
        " WHERE r.workspace_id = $1 AND (r.account_id = $2 OR r.to_account_id = $2) ORDER BY r.id",
      [scope.workspace_id, account_id],
      Template
    )
  end

  def get(%Scope{} = scope, id) do
    with id when is_binary(id) <- Params.cast_id(id),
         %Template{} = template <-
           DB.one(
             @select <> " WHERE r.id = $1 AND r.workspace_id = $2",
             [id, scope.workspace_id],
             Template
           ) do
      {:ok, template}
    else
      _ -> {:error, :not_found}
    end
  end

  @doc "The `n`-th date of the schedule; month and year steps keep the anchor's day where it exists."
  def date_at(%Template{unit: unit, every: every, anchor_on: anchor}, n) do
    case unit do
      "week" -> Date.add(anchor, 7 * every * n)
      "month" -> Date.shift(anchor, month: every * n)
      "year" -> Date.shift(anchor, year: every * n)
    end
  end

  @doc "The oldest date not yet paid or skipped."
  def next_due(%Template{} = template), do: template |> schedule() |> Enum.at(0)

  @doc "Due dates up to `to`, oldest first, at most #{@max_due}."
  def due_dates(%Template{} = template, to) do
    template
    |> schedule()
    |> Stream.take_while(&(Date.compare(&1, to) != :gt))
    |> Enum.take(@max_due)
  end

  defp schedule(template) do
    Stream.iterate(0, &(&1 + 1))
    |> Stream.map(&date_at(template, &1))
    |> Stream.filter(&(is_nil(template.last_due_on) or Date.after?(&1, template.last_due_on)))
  end

  @doc """
  Due payments of the active templates up to `to` (default today in the
  workspace timezone), oldest first: `%{template: t, due_on: date}`.
  """
  def due(%Scope{} = scope, params \\ %{}) do
    with {:ok, to} <- Params.date(params, "to", fn -> Workspaces.today(scope) end) do
      due =
        for template <- list(scope),
            is_nil(template.paused_at),
            due_on <- due_dates(template, to),
            do: %{template: template, due_on: due_on}

      {:ok, Enum.sort_by(due, & &1.due_on, Date)}
    end
  end

  @doc """
  Creates a template. Params: type (expense, income, transfer), account_id,
  to_account_id (transfer), category_id, amount (omitted when it differs every
  time), description, unit (week, month, year; default month), every (1–12),
  anchor_on (the first date, default today), auto (needs an amount).

  With `transaction_id`, that operation is recorded as the payment for
  anchor_on: a template made from an operation already paid.
  """
  def create(%Scope{} = scope, params) do
    DB.transact(fn ->
      with {:ok, %{attrs: attrs, link: link}} <-
             Params.all(attrs: validate(scope, params), link: linked(scope, params)) do
        %{rows: [[id]]} =
          DB.query!(
            """
            INSERT INTO recurring
              (workspace_id, type, account_id, to_account_id, currency, category_id, amount,
               description, unit, every, anchor_on, auto, created_by)
            VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13)
            RETURNING id
            """,
            [scope.workspace_id | values(attrs)] ++ [scope.user_id]
          )

        if link, do: record_payment(scope, id, attrs.anchor_on, link, "transaction_id")
        {:ok, template} = get(scope, id)

        Activity.record(scope, "recurring.created", "recurring", id, data: summary(template))
        {:ok, template}
      end
    end)
  end

  @doc """
  Changes a template; `version` is required and a concurrent change returns
  `{:error, :stale}`. Fields as for `create/2`, plus `paused`.
  """
  def update(%Scope{} = scope, id, params) do
    DB.transact(fn ->
      with {:ok, template} <- lock(scope, id),
           :ok <- check_version(template, params),
           merged = Map.merge(to_params(template), Map.drop(params, ["version"])),
           {:ok, attrs} <- validate(scope, merged, keep(template)),
           :ok <- check_anchor(template, attrs) do
        DB.query!(
          """
          UPDATE recurring SET type = $3, account_id = $4, to_account_id = $5, currency = $6,
            category_id = $7, amount = $8, description = $9, unit = $10, every = $11,
            anchor_on = $12, auto = $13,
            paused_at = CASE WHEN $14::boolean IS NULL THEN paused_at
                             WHEN $14 THEN coalesce(paused_at, now()) END,
            version = version + 1, updated_at = now()
          WHERE id = $1 AND workspace_id = $2
          """,
          [template.id, scope.workspace_id | values(attrs)] ++ [attrs.paused]
        )

        {:ok, updated} = get(scope, template.id)
        changes = Activity.diff(summary(template), summary(updated), Map.keys(summary(updated)))

        if changes != %{} do
          Activity.record(scope, "recurring.updated", "recurring", template.id,
            changes: changes,
            data: %{"description" => updated.description}
          )
        end

        {:ok, updated}
      end
    end)
  end

  @doc "Deletes a template and its payment records; the posted operations stay."
  def delete(%Scope{} = scope, id) do
    DB.transact(fn ->
      with {:ok, template} <- lock(scope, id) do
        DB.query!("DELETE FROM recurring WHERE id = $1 AND workspace_id = $2", [
          template.id,
          scope.workspace_id
        ])

        Activity.record(scope, "recurring.deleted", "recurring", template.id,
          data: summary(template)
        )

        {:ok, template}
      end
    end)
  end

  @doc """
  Pays the oldest due date (`due_on`, required, must be it): posts the
  operation dated `occurred_on` (default due_on, or today if due_on is still
  ahead) for `amount` (default the template's; required when it has none).
  Returns the transaction.
  """
  def pay(%Scope{} = scope, id, params) do
    DB.transact(fn ->
      with {:ok, template} <- lock(scope, id),
           {:ok, due_on} <- due_param(template, params),
           {:ok, %{occurred_on: occurred_on, amount: amount}} <-
             Params.all(
               occurred_on: Params.date(params, "occurred_on", nil),
               amount: payment_amount(template, params)
             ),
           occurred_on = occurred_on || default_date(scope, due_on),
           {:ok, transaction} <- Ledger.create(scope, operation(template, amount, occurred_on)) do
        record_payment(scope, template.id, due_on, transaction.id, "due_on")

        Activity.record(scope, "recurring.paid", "recurring", template.id,
          data: %{
            "description" => template.description,
            "due_on" => due_on,
            "transaction_id" => transaction.id
          }
        )

        {:ok, transaction}
      end
    end)
  end

  @doc "Skips the oldest due date (`due_on`, required, must be it)."
  def skip(%Scope{} = scope, id, params) do
    DB.transact(fn ->
      with {:ok, template} <- lock(scope, id),
           {:ok, due_on} <- due_param(template, params) do
        record_payment(scope, template.id, due_on, nil, "due_on")

        Activity.record(scope, "recurring.skipped", "recurring", template.id,
          data: %{"description" => template.description, "due_on" => due_on}
        )

        get(scope, template.id)
      end
    end)
  end

  @doc """
  Takes back the skip of `due_on`, so the date is due again. Only the latest
  marked date can be taken back: due dates are the ones after it. A paid date
  is taken back by deleting its transaction.
  """
  def unskip(%Scope{} = scope, id, due_on) do
    DB.transact(fn ->
      with {:ok, template} <- lock(scope, id),
           {:ok, due_on} <- Params.date(%{"due_on" => due_on}, "due_on", nil),
           %{transaction_id: transaction_id} <-
             DB.one(
               "SELECT transaction_id FROM recurring_payments WHERE recurring_id = $1 AND due_on = $2",
               [template.id, due_on]
             ) || {:error, :not_found},
           :ok <- check_unskip(template, due_on, transaction_id) do
        DB.query!("DELETE FROM recurring_payments WHERE recurring_id = $1 AND due_on = $2", [
          template.id,
          due_on
        ])

        Activity.record(scope, "recurring.unskipped", "recurring", template.id,
          data: %{"description" => template.description, "due_on" => due_on}
        )

        get(scope, template.id)
      end
    end)
  end

  defp check_unskip(template, due_on, transaction_id) do
    cond do
      transaction_id -> Params.invalid("due_on", :paid)
      due_on != template.last_due_on -> Params.invalid("due_on", :not_last)
      true -> :ok
    end
  end

  @doc """
  The `recurring.post` job: pays the due dates of every automatic template
  (of one workspace with `"workspace_id"`), up to today in its workspace,
  acting as the template's author. A date that cannot be posted (an archived
  account, an author who left) stays due and is logged. Returns how many
  were paid, by workspace.
  """
  def post_auto(args \\ %{}) do
    templates =
      DB.all(
        """
        SELECT id, workspace_id, created_by FROM recurring
        WHERE auto AND paused_at IS NULL AND ($1::uuid IS NULL OR workspace_id = $1)
        """,
        [args["workspace_id"]]
      )

    posted =
      for %{id: id, workspace_id: workspace_id, created_by: user_id} <- templates,
          {:ok, scope} <- [Workspaces.authorize(user_id, workspace_id)],
          {:ok, template} <- [get(scope, id)],
          due_on <- due_dates(template, Workspaces.today(scope)),
          reduce: %{} do
        posted ->
          case pay(scope, id, %{"due_on" => Date.to_iso8601(due_on)}) do
            {:ok, _} ->
              Map.update(posted, workspace_id, 1, &(&1 + 1))

            error ->
              Logger.warning("recurring #{id} #{due_on} not posted: #{inspect(error)}")
              posted
          end
      end

    {:ok, %{"posted" => posted}}
  end

  defp lock(scope, id) do
    with id when is_binary(id) <- Params.cast_id(id),
         %{} <-
           DB.one("SELECT id FROM recurring WHERE id = $1 AND workspace_id = $2 FOR UPDATE", [
             id,
             scope.workspace_id
           ]) do
      get(scope, id)
    else
      _ -> {:error, :not_found}
    end
  end

  defp check_version(template, params) do
    case Map.get(params, "version") do
      nil -> Params.invalid("version", :required)
      version when version == template.version -> :ok
      _ -> {:error, :stale}
    end
  end

  # Payments go in order: only the oldest due date can be paid or skipped.
  defp due_param(template, params) do
    with {:ok, due_on} <- Params.date(params, "due_on", nil) do
      cond do
        is_nil(due_on) ->
          Params.invalid("due_on", :required)

        due_on != next_due(template) ->
          Params.invalid("due_on", :not_due, %{next: next_due(template)})

        true ->
          {:ok, due_on}
      end
    end
  end

  defp payment_amount(template, params) do
    with {:ok, amount} <- Params.amount(params, "amount", template.currency, positive: true) do
      if amount || template.amount,
        do: {:ok, amount || template.amount},
        else: Params.invalid("amount", :required)
    end
  end

  # A payment made ahead of its date happened today.
  defp default_date(scope, due_on) do
    today = Workspaces.today(scope)
    if Date.after?(due_on, today), do: today, else: due_on
  end

  defp operation(template, amount, occurred_on) do
    base = %{
      "description" => template.description,
      "occurred_on" => Date.to_iso8601(occurred_on),
      "amount" => Money.format(amount, template.currency)
    }

    case template.type do
      "transfer" ->
        Map.merge(base, %{
          "type" => "transfer",
          "from_account_id" => template.account_id,
          "to_account_id" => template.to_account_id
        })

      type ->
        Map.merge(base, %{
          "type" => type,
          "account_id" => template.account_id,
          "category_id" => template.category_id
        })
    end
  end

  # A date is paid once: a concurrent payment of the same date loses.
  defp record_payment(scope, id, due_on, transaction_id, field) do
    result =
      DB.query(
        """
        INSERT INTO recurring_payments (recurring_id, workspace_id, due_on, transaction_id)
        VALUES ($1, $2, $3, $4)
        """,
        [id, scope.workspace_id, due_on, transaction_id]
      )

    case result do
      {:ok, _} ->
        :ok

      {:error, error} ->
        case DB.constraint_violation(error) do
          {:unique_violation, "recurring_payments_pkey"} -> DB.rollback(:stale)
          {:unique_violation, _} -> DB.rollback({:invalid, %{field => %{code: :already_linked}}})
          _ -> raise error
        end
    end
  end

  defp linked(scope, params) do
    with {:ok, id} when not is_nil(id) <- Params.id(params, "transaction_id") do
      case Ledger.get(scope, id) do
        {:ok, _} -> {:ok, id}
        {:error, :not_found} -> Params.invalid("transaction_id", :not_found)
      end
    end
  end

  defp validate(scope, params, keep \\ MapSet.new()) do
    with {:ok, base} <-
           Params.all(
             type: Params.one_of(params, "type", @types, required: true),
             account: account(scope, params, "account_id", keep),
             description: Params.string(params, "description", max: 500),
             unit: Params.one_of(params, "unit", @units, default: "month"),
             every: Params.integer(params, "every", 1, 1, 12),
             anchor_on: Params.date(params, "anchor_on", fn -> Workspaces.today(scope) end),
             auto: Params.boolean(params, "auto"),
             paused: Params.boolean(params, "paused")
           ),
         {:ok, details} <-
           Params.all(
             to_account_id: to_account(scope, params, base, keep),
             category_id: category(scope, params, base.type, keep),
             amount: Params.amount(params, "amount", base.account.currency, positive: true)
           ),
         :ok <-
           if(base.auto && is_nil(details.amount),
             do: Params.invalid("auto", :requires_amount),
             else: :ok
           ) do
      {:ok, Map.merge(base, details)}
    end
  end

  defp account(scope, params, field, keep) do
    with {:ok, id} <- Params.id(params, field, required: true) do
      Accounts.fetch_for_posting(scope, field, id, MapSet.member?(keep, id))
    end
  end

  defp to_account(scope, params, %{type: "transfer", account: from}, keep) do
    with {:ok, to} <- account(scope, params, "to_account_id", keep) do
      cond do
        to.id == from.id -> Params.invalid("to_account_id", :same_account)
        to.currency != from.currency -> Params.invalid("to_account_id", :currency_mismatch)
        true -> {:ok, to.id}
      end
    end
  end

  defp to_account(_scope, _params, _base, _keep), do: {:ok, nil}

  defp category(_scope, _params, "transfer", _keep), do: {:ok, nil}

  defp category(scope, params, kind, keep) do
    with {:ok, id} when not is_nil(id) <- Params.id(params, "category_id") do
      case Categories.get(scope, id) do
        {:ok, %{kind: ^kind, archived_at: archived}} ->
          if is_nil(archived) or MapSet.member?(keep, id),
            do: {:ok, id},
            else: Params.invalid("category_id", :archived)

        {:ok, _} ->
          Params.invalid("category_id", :wrong_kind, %{expected: kind})

        {:error, :not_found} ->
          Params.invalid("category_id", :not_found)
      end
    end
  end

  # An edit may keep the archived accounts and category the template already has.
  # The schedule moved to a new start goes on after the latest paid or
  # skipped date: a start before it would bring back a date already done
  # with (a second payment for the month); the payments made stay as they are.
  defp check_anchor(%Template{anchor_on: same}, %{anchor_on: same}), do: :ok

  defp check_anchor(%Template{last_due_on: %Date{} = last}, %{anchor_on: anchor}) do
    if Date.after?(anchor, last),
      do: :ok,
      else: Params.invalid("anchor_on", :not_after_paid, %{last: last})
  end

  defp check_anchor(_template, _attrs), do: :ok

  defp keep(template),
    do: MapSet.new([template.account_id, template.to_account_id, template.category_id])

  defp values(attrs) do
    [
      attrs.type,
      attrs.account.id,
      attrs.to_account_id,
      attrs.account.currency,
      attrs.category_id,
      attrs.amount,
      attrs.description,
      attrs.unit,
      attrs.every,
      attrs.anchor_on,
      attrs.auto || false
    ]
  end

  defp to_params(t) do
    %{
      "type" => t.type,
      "account_id" => t.account_id,
      "to_account_id" => t.to_account_id,
      "category_id" => t.category_id,
      "amount" => t.amount && Money.format(t.amount, t.currency),
      "description" => t.description,
      "unit" => t.unit,
      "every" => t.every,
      "anchor_on" => Date.to_iso8601(t.anchor_on),
      "auto" => t.auto
    }
  end

  defp summary(t) do
    %{
      description: t.description,
      type: t.type,
      account_id: t.account_id,
      to_account_id: t.to_account_id,
      category_id: t.category_id,
      amount: t.amount && Money.format(t.amount, t.currency),
      currency: t.currency,
      unit: t.unit,
      every: t.every,
      anchor_on: t.anchor_on,
      auto: t.auto,
      paused: t.paused_at != nil
    }
  end
end
