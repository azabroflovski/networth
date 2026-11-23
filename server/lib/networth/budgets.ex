defmodule Networth.Budgets do
  @moduledoc """
  Monthly spending limits per expense category and currency.

  A limit applies from its month until a limit for the same category and
  currency set for a later month; amount 0 ends it. Spending comes from
  `Reports.income_expense/2`, so subcategories, splits, reversals and fees
  count exactly as in reports. A budget on a top-level category covers its
  subcategories.
  """

  alias Networth.{Activity, Categories, DB, Money, Params, Reports, Scope, Workspaces}
  alias Networth.Budgets.Budget

  @doc """
  Sets the limit for a category and currency from `month` ("YYYY-MM",
  default: the current month in the workspace timezone) onwards.
  """
  def set(%Scope{} = scope, params) do
    with {:ok, %{category_id: category_id, currency: currency, month: month}} <-
           Params.all(
             category_id: Params.id(params, "category_id", required: true),
             currency: Params.currency(params, "currency"),
             month: month(scope, params)
           ),
         {:ok, %{amount: amount}} <-
           Params.all(
             category: expense_category(scope, category_id),
             amount: non_negative_amount(params, currency)
           ) do
      DB.transaction(fn ->
        previous =
          scope
          |> limits(month)
          |> Enum.find_value(
            &(&1.category_id == category_id and &1.currency == currency and &1.amount)
          )

        budget =
          DB.one(
            """
            INSERT INTO budgets (workspace_id, category_id, currency, starts_on, amount, updated_by)
            VALUES ($1, $2, $3, $4, $5, $6)
            ON CONFLICT (workspace_id, category_id, currency, starts_on)
            DO UPDATE SET amount = EXCLUDED.amount, updated_by = EXCLUDED.updated_by, updated_at = now()
            RETURNING *
            """,
            [scope.workspace_id, category_id, currency, month, amount, scope.user_id],
            Budget
          )

        {:ok, category} = Categories.get(scope, category_id)
        format = &(&1 && Money.format(&1, currency))

        Activity.record(scope, "budget.updated", "category", category_id,
          changes: %{"limit" => [format.(previous), format.(amount)]},
          data: %{
            "category_name" => category.name,
            "currency" => currency,
            "month" => Calendar.strftime(month, "%Y-%m")
          }
        )

        budget
      end)
    end
  end

  # Limits in effect for `month`: per category and currency, the row with the
  # latest starts_on not after it. A 0 amount means the budget was ended.
  @doc "The limits in force in `month` (its first day): category, currency, amount."
  def limits(%Scope{} = scope, month) do
    DB.all(
      """
      SELECT * FROM (
        SELECT DISTINCT ON (category_id, currency) category_id, currency, amount
        FROM budgets WHERE workspace_id = $1 AND starts_on <= $2
        ORDER BY category_id, currency, starts_on DESC
      ) b WHERE amount > 0
      """,
      [scope.workspace_id, month]
    )
  end

  defp non_negative_amount(params, currency) do
    with {:ok, amount} <- Params.amount(params, "amount", currency, required: true) do
      if amount < 0, do: Params.invalid("amount", :negative), else: {:ok, amount}
    end
  end

  defp expense_category(scope, id) do
    case Categories.get(scope, id) do
      {:ok, %{kind: "expense", archived_at: nil} = category} -> {:ok, category}
      {:ok, %{kind: "expense"}} -> Params.invalid("category_id", :archived)
      {:ok, _} -> Params.invalid("category_id", :wrong_kind, %{expected: "expense"})
      {:error, :not_found} -> Params.invalid("category_id", :not_found)
    end
  end

  @doc """
  Limits in effect for `month` with spending: limit, spent, remaining
  (negative when over budget) and percent spent (rounded down). With `in`,
  only the limits in that currency, against all spending in it by the rates
  (`Reports.income_expense/2`).
  """
  def report(%Scope{} = scope, params) do
    with {:ok, month} <- month(scope, params),
         {:ok, %{currencies: currencies}} <-
           Reports.income_expense(
             scope,
             Map.merge(Map.take(params, ["in"]), %{
               "from" => Date.to_iso8601(month),
               "to" => Date.to_iso8601(Date.end_of_month(month))
             })
           ) do
      into = params["in"] && String.upcase(params["in"])
      limits = for l <- limits(scope, month), into == nil or l.currency == into, do: l

      spent =
        for %{currency: currency, expense: %{categories: tops}} <- currencies,
            top <- tops,
            category <- [top | top.subcategories],
            into: %{},
            do: {{currency, category.category_id}, category.total}

      names = scope |> Categories.list() |> Map.new(&{&1.id, &1.name})

      budgets =
        limits
        |> Enum.map(fn %{category_id: id, currency: currency, amount: limit} ->
          spent = Map.get(spent, {currency, id}, 0)

          %{
            category_id: id,
            name: names[id],
            currency: currency,
            limit: limit,
            spent: spent,
            remaining: limit - spent,
            percent: div(spent * 100, limit)
          }
        end)
        |> Enum.sort_by(&{&1.name, &1.currency})

      {:ok, %{month: month, budgets: budgets}}
    end
  end

  defp month(scope, params) do
    case Map.get(params, "month") do
      nil ->
        {:ok, scope |> Workspaces.today() |> Date.beginning_of_month()}

      value when is_binary(value) ->
        case Date.from_iso8601(value <> "-01") do
          {:ok, date} when byte_size(value) == 7 -> {:ok, date}
          _ -> Params.invalid("month", :invalid_month)
        end

      _ ->
        Params.invalid("month", :invalid_month)
    end
  end
end
