defmodule Networth.Reports do
  @moduledoc """
  Read-only reports computed from ledger entries.

  Amounts are minor units per currency. Periods are inclusive ranges of
  `occurred_on` dates. Reversals need no special handling: they negate the
  original entries (with their categories) and simply net out.

  With `in` (a currency), a report is all in that one currency, estimated by
  the workspace's rates (`Rates.convert_each/4`): an operation by its own
  day's rate, a balance by the rate of its date. Its `conversion` tells the
  rates used and the currencies left out for want of one; without `in` it
  is nil and nothing is converted.
  """

  alias Networth.{Accounts, Budgets, Categories, DB, Params, Rates, Scope, Workspaces}

  @doc """
  Income and expenses for a period, per currency: totals, net and a breakdown
  by top-level category with subcategories. Lines without a category are
  reported under `category_id: nil`. `recurring` is the part of a total that
  paid a recurring payment. `adjustments`: what balance corrections added to net
  worth (negative when they took from it), not part of income or expense.
  With `account_ids`, only operations touching one of those accounts count;
  with `in`, all in that currency.
  """
  def income_expense(%Scope{} = scope, params) do
    with {:ok, from, to} <- period(params),
         {:ok, account_ids} <- Params.ids(params, "account_ids"),
         {:ok, into} <- into(params) do
      rows =
        DB.all(
          """
          SELECT e.currency, t.occurred_on AS on, e.category_id,
            CASE WHEN t.type = 'adjustment' THEN 'adjustment' ELSE e.account_kind END AS kind,
            sum(e.amount)::bigint AS amount,
            coalesce(sum(e.amount) FILTER (WHERE p.transaction_id IS NOT NULL), 0)::bigint AS recurring
          FROM ledger_entries e JOIN transactions t ON t.id = e.transaction_id
          LEFT JOIN recurring_payments p ON p.transaction_id = t.id
          WHERE e.workspace_id = $1
            AND (e.account_kind IN ('income', 'expense')
              OR (t.type = 'adjustment' AND e.account_kind = 'equity'))
            AND t.occurred_on BETWEEN $2 AND $3
            AND (cardinality($4::uuid[]) = 0 OR EXISTS (
              SELECT 1 FROM ledger_entries s WHERE s.transaction_id = t.id AND s.account_id = ANY($4)))
          GROUP BY e.currency, t.occurred_on, 4, e.category_id
          """,
          [scope.workspace_id, from, to, account_ids]
        )

      {rows, conversion} = in_one(scope, rows, [:amount, :recurring], into)

      rows =
        rows
        |> Enum.group_by(&{&1.currency, &1.kind, &1.category_id})
        |> Enum.map(fn {{currency, kind, category_id}, rows} ->
          %{
            currency: currency,
            kind: kind,
            category_id: category_id,
            amount: rows |> Enum.map(& &1.amount) |> Enum.sum(),
            recurring: rows |> Enum.map(& &1.recurring) |> Enum.sum()
          }
        end)

      categories = scope |> Categories.list() |> Map.new(&{&1.id, &1})

      currencies =
        rows
        |> Enum.group_by(& &1.currency)
        |> Enum.map(fn {currency, rows} ->
          income = breakdown(rows, "income", categories)
          expense = breakdown(rows, "expense", categories)

          # The equity side of an adjustment is the opposite of its effect.
          adjustments =
            for %{kind: "adjustment"} = row <- rows, reduce: 0, do: (sum -> sum - row.amount)

          %{
            currency: currency,
            income: income,
            expense: expense,
            net: income.total - expense.total,
            adjustments: adjustments
          }
        end)
        |> Enum.reject(&(&1.income.total == 0 and &1.expense.total == 0 and &1.adjustments == 0))
        |> Enum.sort_by(& &1.currency)

      {:ok, %{from: from, to: to, currencies: currencies, conversion: conversion}}
    end
  end

  defp into(params),
    do: if(Map.has_key?(params, "in"), do: Params.currency(params, "in"), else: {:ok, nil})

  # Rows of different currencies and days, as they are or all in `into`.
  defp in_one(_scope, rows, _fields, nil), do: {rows, nil}

  defp in_one(scope, rows, fields, into) do
    %{rows: rows, missing: missing, rates: rates} = Rates.convert_each(scope, rows, fields, into)
    {rows, %{currency: into, missing: missing, rates: rates}}
  end

  # Income entries are credits, so their natural (positive) amount is -amount.
  defp breakdown(rows, kind, categories) do
    sign = if kind == "expense", do: 1, else: -1

    lines =
      for %{kind: ^kind} = row <- rows, row.amount != 0 do
        category = categories[row.category_id]
        top_id = category && (category.parent_id || category.id)
        %{top_id: top_id, category: category, total: sign * row.amount}
      end

    tops =
      lines
      |> Enum.group_by(& &1.top_id)
      |> Enum.map(fn {top_id, lines} ->
        subcategories =
          for %{category: %{parent_id: parent} = c, total: total} <- lines,
              parent != nil,
              do: %{category_id: c.id, name: c.name, total: total}

        %{
          category_id: top_id,
          name: top_id && categories[top_id].name,
          total: lines |> Enum.map(& &1.total) |> Enum.sum(),
          subcategories: Enum.sort_by(subcategories, & &1.total, :desc)
        }
      end)
      |> Enum.reject(&(&1.total == 0 and &1.subcategories == []))
      |> Enum.sort_by(& &1.total, :desc)

    recurring =
      for %{kind: ^kind} = row <- rows, reduce: 0, do: (sum -> sum + sign * row.recurring)

    %{total: tops |> Enum.map(& &1.total) |> Enum.sum(), recurring: recurring, categories: tops}
  end

  @doc """
  A category month by month: the last `months` months (default 6, at most
  24) up to `to` (default today), oldest first, each with what went through
  the category and its subcategories per currency (spent for an expense
  category, received for an income one) and the limit in force then, if any.
  With `in`, all in that currency, and only its limits.
  `{:error, :not_found}` for another workspace's category.
  """
  def category_months(%Scope{} = scope, category_id, params) do
    with {:ok, category} <- Categories.get(scope, category_id),
         {:ok, %{months: months, to: to, into: into}} <-
           Params.all(
             months: Params.integer(params, "months", 6, 1, 24),
             to: Params.date(params, "to", fn -> Workspaces.today(scope) end),
             into: into(params)
           ) do
      last = Date.beginning_of_month(to)
      first = Date.shift(last, month: -(months - 1))
      sign = if category.kind == "expense", do: 1, else: -1

      totals =
        DB.all(
          """
          SELECT date_trunc('month', t.occurred_on)::date AS month, t.occurred_on AS on,
            e.currency, sum(e.amount)::bigint AS amount
          FROM ledger_entries e JOIN transactions t ON t.id = e.transaction_id
          WHERE e.workspace_id = $1 AND e.account_kind = $2
            AND e.category_id IN (SELECT id FROM categories WHERE id = $3 OR parent_id = $3)
            AND t.occurred_on BETWEEN $4 AND $5
          GROUP BY 1, 2, 3
          """,
          [scope.workspace_id, category.kind, category.id, first, to]
        )

      {totals, conversion} = in_one(scope, totals, [:amount], into)

      points =
        for back <- (months - 1)..0//-1 do
          month = Date.shift(last, month: -back)

          spent =
            for %{month: ^month} = row <- totals, reduce: %{} do
              spent ->
                Map.update(spent, row.currency, sign * row.amount, &(&1 + sign * row.amount))
            end

          limits =
            for %{category_id: id} = limit <- Budgets.limits(scope, month),
                id == category.id,
                into == nil or limit.currency == into,
                into: %{},
                do: {limit.currency, limit.amount}

          currencies =
            (Map.keys(spent) ++ Map.keys(limits))
            |> Enum.uniq()
            |> Enum.sort()
            |> Enum.map(&%{currency: &1, total: Map.get(spent, &1, 0), limit: limits[&1]})

          %{month: month, currencies: currencies}
        end

      {:ok, %{category: category, months: points, conversion: conversion}}
    end
  end

  @doc "Balances of all user accounts at the end of the given date (`on`)."
  def balances(%Scope{} = scope, params) do
    with {:ok, on} <- required_date(params, "on") do
      {:ok, %{on: on, accounts: Accounts.list(scope, on: on)}}
    end
  end

  @doc """
  Net worth at the end of `on` (default: today in the workspace timezone),
  per currency: assets (`owed`, what people owe, among them), liabilities
  (as amounts owed) and net = assets − liabilities. Archived accounts count.
  With `account_ids`, only those accounts; with `in`, all in that currency
  by the rates of `on`. `total` estimates it all in one currency (`in`,
  default the workspace's base), rounded once (`Rates.convert/4`).
  """
  def net_worth(%Scope{} = scope, params) do
    with {:ok, on} <- Params.date(params, "on", fn -> Workspaces.today(scope) end),
         {:ok, account_ids} <- Params.ids(params, "account_ids"),
         {:ok, into} <- into(params),
         {:ok, %{accounts: accounts}} <- balances(scope, %{"on" => Date.to_iso8601(on)}) do
      currencies =
        accounts
        |> Enum.filter(&(account_ids == [] or &1.id in account_ids))
        |> Enum.group_by(& &1.currency)
        |> Enum.map(fn {currency, accounts} ->
          {assets, liabilities, owed} = split(accounts)
          %{currency: currency, on: on, assets: assets, liabilities: liabilities, owed: owed}
        end)

      nets = for c <- currencies, do: %{currency: c.currency, amount: c.assets - c.liabilities}
      total = Rates.convert(scope, nets, into || Workspaces.get(scope).base_currency, on)
      {currencies, conversion} = in_one(scope, currencies, [:assets, :liabilities, :owed], into)

      currencies =
        currencies
        |> Enum.group_by(& &1.currency)
        |> Enum.map(fn {currency, parts} ->
          [assets, liabilities, owed] =
            for key <- [:assets, :liabilities, :owed],
                do: parts |> Enum.map(&Map.fetch!(&1, key)) |> Enum.sum()

          %{
            currency: currency,
            assets: assets,
            liabilities: liabilities,
            owed: owed,
            net: assets - liabilities
          }
        end)
        |> Enum.sort_by(& &1.currency)

      {:ok, %{on: on, currencies: currencies, total: total, conversion: conversion}}
    end
  end

  @doc """
  Net worth at the end of each of the last `months` months (default 12, at
  most 60) up to `to` (default today), whose own month ends on `to`: one point
  per month, oldest first, for the trend. Each point is a `net_worth/2`, with
  the same `account_ids` and `in`. `started_on`: the day of the workspace's
  first operation (an opening balance, usually), where all its history
  begins; nil before any.
  """
  def net_worth_history(%Scope{} = scope, params) do
    with {:ok, %{months: months, to: to, account_ids: account_ids, into: into}} <-
           Params.all(
             months: Params.integer(params, "months", 12, 1, 60),
             to: Params.date(params, "to", fn -> Workspaces.today(scope) end),
             account_ids: Params.ids(params, "account_ids"),
             into: into(params)
           ) do
      points =
        for back <- (months - 1)..0//-1 do
          on = to |> Date.beginning_of_month() |> Date.shift(month: -back) |> Date.end_of_month()
          on = if Date.compare(on, to) == :gt, do: to, else: on

          params = %{"on" => Date.to_iso8601(on), "account_ids" => account_ids}
          {:ok, point} = net_worth(scope, if(into, do: Map.put(params, "in", into), else: params))

          point
        end

      %{started_on: started_on} =
        DB.one(
          "SELECT min(occurred_on) AS started_on FROM transactions WHERE workspace_id = $1",
          [scope.workspace_id]
        )

      {:ok, %{points: points, started_on: started_on}}
    end
  end

  # What a person owes me is an asset, and owed; what I owe them (their
  # account below zero) is a liability, not a smaller asset.
  defp split(accounts) do
    Enum.reduce(accounts, {0, 0, 0}, fn
      %{type: "person", balance: balance}, {assets, liabilities, owed} when balance < 0 ->
        {assets, liabilities - balance, owed}

      %{type: "person", balance: balance}, {assets, liabilities, owed} ->
        {assets + balance, liabilities, owed + balance}

      %{kind: "asset", balance: balance}, {assets, liabilities, owed} ->
        {assets + balance, liabilities, owed}

      %{kind: "liability", balance: balance}, {assets, liabilities, owed} ->
        {assets, liabilities + balance, owed}

      _, totals ->
        totals
    end)
  end

  @doc """
  Movement on one account over a period, in the account's natural sign:
  balance before the period, money in, money out, what balance corrections
  changed (`adjusted`, apart from in and out) and balance at the end.
  """
  def account_activity(%Scope{} = scope, account_id, params) do
    with {:ok, account} <- Accounts.get(scope, account_id),
         {:ok, from, to} <- period(params) do
      sign = Accounts.sign(account.kind)

      totals =
        DB.one(
          """
          SELECT
            coalesce(sum(e.amount) FILTER (WHERE t.occurred_on < $2), 0)::bigint AS before,
            coalesce(sum(e.amount * $4) FILTER (WHERE t.occurred_on BETWEEN $2 AND $3 AND t.type <> 'adjustment' AND e.amount * $4 > 0), 0)::bigint AS inflow,
            coalesce(-sum(e.amount * $4) FILTER (WHERE t.occurred_on BETWEEN $2 AND $3 AND t.type <> 'adjustment' AND e.amount * $4 < 0), 0)::bigint AS outflow,
            coalesce(sum(e.amount * $4) FILTER (WHERE t.occurred_on BETWEEN $2 AND $3 AND t.type = 'adjustment'), 0)::bigint AS adjusted
          FROM ledger_entries e JOIN transactions t ON t.id = e.transaction_id
          WHERE e.account_id = $1 AND t.occurred_on <= $3
          """,
          [account.id, from, to, sign]
        )

      opening = sign * totals.before

      {:ok,
       %{
         account: account,
         from: from,
         to: to,
         opening_balance: opening,
         inflow: totals.inflow,
         outflow: totals.outflow,
         adjusted: totals.adjusted,
         closing_balance: opening + totals.inflow - totals.outflow + totals.adjusted
       }}
    end
  end

  defp period(params) do
    with {:ok, %{from: from, to: to}} <-
           Params.all(from: required_date(params, "from"), to: required_date(params, "to")) do
      if Date.compare(from, to) == :gt,
        do: Params.invalid("to", :before_from),
        else: {:ok, from, to}
    end
  end

  defp required_date(params, key) do
    case Params.date(params, key, nil) do
      {:ok, nil} -> Params.invalid(key, :required)
      result -> result
    end
  end
end
