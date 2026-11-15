defmodule Networth.Reports do
  @moduledoc """
  Read-only reports computed from ledger entries.

  Amounts are minor units per currency and are never converted. Periods are
  inclusive ranges of `occurred_on` dates. Reversals need no special handling:
  they negate the original entries (with their categories) and simply net out.
  """

  alias Networth.{Accounts, Budgets, Categories, DB, Params, Scope, Workspaces}

  @doc """
  Income and expenses for a period, per currency: totals, net and a breakdown
  by top-level category with subcategories. Lines without a category are
  reported under `category_id: nil`.
  """
  def income_expense(%Scope{} = scope, params) do
    with {:ok, from, to} <- period(params) do
      rows =
        DB.all(
          """
          SELECT e.currency, e.account_kind AS kind, e.category_id, sum(e.amount)::bigint AS amount
          FROM ledger_entries e JOIN transactions t ON t.id = e.transaction_id
          WHERE e.workspace_id = $1 AND e.account_kind IN ('income', 'expense')
            AND t.occurred_on BETWEEN $2 AND $3
          GROUP BY e.currency, e.account_kind, e.category_id
          """,
          [scope.workspace_id, from, to]
        )

      categories = scope |> Categories.list() |> Map.new(&{&1.id, &1})

      currencies =
        rows
        |> Enum.group_by(& &1.currency)
        |> Enum.map(fn {currency, rows} ->
          income = breakdown(rows, "income", categories)
          expense = breakdown(rows, "expense", categories)

          %{
            currency: currency,
            income: income,
            expense: expense,
            net: income.total - expense.total
          }
        end)
        |> Enum.reject(&(&1.income.total == 0 and &1.expense.total == 0 and &1.net == 0))
        |> Enum.sort_by(& &1.currency)

      {:ok, %{from: from, to: to, currencies: currencies}}
    end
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

    %{total: tops |> Enum.map(& &1.total) |> Enum.sum(), categories: tops}
  end

  @doc """
  A category month by month: the last `months` months (default 6, at most
  24) up to `to` (default today), oldest first, each with what went through
  the category and its subcategories per currency (spent for an expense
  category, received for an income one) and the limit in force then, if any.
  `{:error, :not_found}` for another workspace's category.
  """
  def category_months(%Scope{} = scope, category_id, params) do
    with {:ok, category} <- Categories.get(scope, category_id),
         {:ok, %{months: months, to: to}} <-
           Params.all(
             months: Params.integer(params, "months", 6, 1, 24),
             to: Params.date(params, "to", fn -> Workspaces.today(scope) end)
           ) do
      last = Date.beginning_of_month(to)
      first = Date.shift(last, month: -(months - 1))
      sign = if category.kind == "expense", do: 1, else: -1

      totals =
        DB.all(
          """
          SELECT date_trunc('month', t.occurred_on)::date AS month, e.currency,
            sum(e.amount)::bigint AS amount
          FROM ledger_entries e JOIN transactions t ON t.id = e.transaction_id
          WHERE e.workspace_id = $1 AND e.account_kind = $2
            AND e.category_id IN (SELECT id FROM categories WHERE id = $3 OR parent_id = $3)
            AND t.occurred_on BETWEEN $4 AND $5
          GROUP BY 1, 2
          """,
          [scope.workspace_id, category.kind, category.id, first, to]
        )

      points =
        for back <- (months - 1)..0//-1 do
          month = Date.shift(last, month: -back)

          spent =
            for %{month: ^month} = row <- totals, into: %{}, do: {row.currency, sign * row.amount}

          limits =
            for %{category_id: id} = limit <- Budgets.limits(scope, month),
                id == category.id,
                into: %{},
                do: {limit.currency, limit.amount}

          currencies =
            (Map.keys(spent) ++ Map.keys(limits))
            |> Enum.uniq()
            |> Enum.sort()
            |> Enum.map(&%{currency: &1, total: Map.get(spent, &1, 0), limit: limits[&1]})

          %{month: month, currencies: currencies}
        end

      {:ok, %{category: category, months: points}}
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
  per currency: assets, liabilities (as amounts owed) and net = assets −
  liabilities. Archived accounts count; currencies are never combined.
  """
  def net_worth(%Scope{} = scope, params) do
    with {:ok, on} <- Params.date(params, "on", fn -> Workspaces.today(scope) end),
         {:ok, %{accounts: accounts}} <- balances(scope, %{"on" => Date.to_iso8601(on)}) do
      currencies =
        accounts
        |> Enum.group_by(& &1.currency)
        |> Enum.map(fn {currency, accounts} ->
          {assets, liabilities} = split(accounts)

          %{
            currency: currency,
            assets: assets,
            liabilities: liabilities,
            net: assets - liabilities
          }
        end)
        |> Enum.sort_by(& &1.currency)

      {:ok, %{on: on, currencies: currencies}}
    end
  end

  @doc """
  Net worth at the end of each of the last `months` months (default 12, at
  most 60) up to `to` (default today), whose own month ends on `to`: one point
  per month, oldest first, for the trend. Each point is a `net_worth/2`.
  """
  def net_worth_history(%Scope{} = scope, params) do
    with {:ok, %{months: months, to: to}} <-
           Params.all(
             months: Params.integer(params, "months", 12, 1, 60),
             to: Params.date(params, "to", fn -> Workspaces.today(scope) end)
           ) do
      points =
        for back <- (months - 1)..0//-1 do
          on = to |> Date.beginning_of_month() |> Date.shift(month: -back) |> Date.end_of_month()
          on = if Date.compare(on, to) == :gt, do: to, else: on
          {:ok, point} = net_worth(scope, %{"on" => Date.to_iso8601(on)})
          point
        end

      {:ok, %{points: points}}
    end
  end

  # What a person owes me is an asset; what I owe them (their account below
  # zero) is a liability, not a smaller asset.
  defp split(accounts) do
    Enum.reduce(accounts, {0, 0}, fn
      %{type: "person", balance: balance}, {assets, liabilities} when balance < 0 ->
        {assets, liabilities - balance}

      %{kind: "asset", balance: balance}, {assets, liabilities} ->
        {assets + balance, liabilities}

      %{kind: "liability", balance: balance}, {assets, liabilities} ->
        {assets, liabilities + balance}

      _, totals ->
        totals
    end)
  end

  @doc """
  Movement on one account over a period, in the account's natural sign:
  balance before the period, money in, money out and balance at the end.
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
            coalesce(sum(e.amount * $4) FILTER (WHERE t.occurred_on BETWEEN $2 AND $3 AND e.amount * $4 > 0), 0)::bigint AS inflow,
            coalesce(-sum(e.amount * $4) FILTER (WHERE t.occurred_on BETWEEN $2 AND $3 AND e.amount * $4 < 0), 0)::bigint AS outflow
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
         closing_balance: opening + totals.inflow - totals.outflow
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
