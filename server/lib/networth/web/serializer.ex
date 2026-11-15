defmodule Networth.Web.Serializer do
  @moduledoc """
  Shapes domain data for API responses. Money amounts are rendered as
  decimal strings in major units together with their currency.
  """

  alias Networth.Money
  alias Networth.Web.ErrorMessages

  def user(u), do: Map.take(u, [:id, :email, :name, :language, :inserted_at, :has_password])

  def workspace(w),
    do: Map.take(w, [:id, :name, :timezone, :role, :deletion_scheduled_at, :inserted_at])

  def member(m), do: Map.take(m, [:user_id, :email, :name, :role, :inserted_at])

  def invitation(i), do: Map.take(i, [:id, :workspace_id, :workspace_name, :email, :inserted_at])

  def currency(c), do: Map.take(c, [:code, :exponent, :name])

  def account(a) do
    a
    |> Map.take([
      :id,
      :name,
      :type,
      :kind,
      :currency,
      :person_id,
      :description,
      :archived_at,
      :inserted_at
    ])
    |> Map.put(:balance, Money.format(a.balance, a.currency))
  end

  def session(s),
    do: Map.take(s, [:id, :method, :user_agent, :ip, :last_seen_at, :inserted_at, :current])

  def provider(p), do: Map.take(p, [:key])

  def identity(i), do: Map.take(i, [:id, :provider, :email, :inserted_at, :last_used_at])

  def person(p), do: Map.take(p, [:id, :name, :description, :inserted_at])

  def category(c),
    do: Map.take(c, [:id, :parent_id, :kind, :name, :system, :archived_at, :inserted_at])

  def recurring(r) do
    r
    |> Map.take([
      :id,
      :type,
      :account_id,
      :to_account_id,
      :currency,
      :category_id,
      :description,
      :unit,
      :every,
      :anchor_on,
      :auto,
      :paused_at,
      :version,
      :last_due_on,
      :last_skipped,
      :inserted_at,
      :updated_at
    ])
    |> Map.put(:amount, r.amount && Money.format(r.amount, r.currency))
    |> Map.put(:next_due_on, Networth.Recurring.next_due(r))
  end

  def due_payment(%{template: template, due_on: due_on}),
    do: %{recurring: recurring(template), due_on: due_on}

  def tag(t), do: Map.take(t, [:id, :name, :color, :inserted_at])

  def account_removal(r), do: r

  def transaction(t) do
    t
    |> Map.take([
      :id,
      :type,
      :occurred_on,
      :description,
      :tag_ids,
      :version,
      :idempotency_key,
      :created_by,
      :inserted_at,
      :updated_at
    ])
    |> Map.put(:entries, Enum.map(t.entries, &entry/1))
    |> Map.put(:exchange, t.exchange && exchange(t.exchange))
    |> Map.put(:debts, Enum.map(t.debts, &debt/1))
  end

  def activity_event(e) do
    e
    |> Map.take([:id, :action, :subject_type, :subject_id, :changes, :data, :inserted_at])
    |> Map.put(:actor, %{id: e.actor_id, name: e.actor_name})
  end

  defp entry(e) do
    e
    |> Map.take([:account_id, :account_name, :account_type, :currency, :category_id])
    |> Map.put(:amount, Money.format(e.amount, e.currency))
  end

  defp debt(d) do
    %{
      person_id: d.person_id,
      person_name: d.person_name,
      account_id: d.account_id,
      currency: d.currency,
      action: d.action,
      amount: Money.format(d.change, d.currency),
      balance_after: Money.format(d.balance_after, d.currency)
    }
  end

  defp exchange(x) do
    %{
      from_account_id: x.from_account_id,
      from_amount: Money.format(x.from_amount, x.from_currency),
      from_currency: x.from_currency,
      to_account_id: x.to_account_id,
      to_amount: Money.format(x.to_amount, x.to_currency),
      to_currency: x.to_currency,
      rate: Decimal.to_string(x.rate, :normal),
      fee_amount: Money.format(x.fee_amount, x.from_currency)
    }
  end

  def totals(totals) do
    %{
      count: totals.count,
      currencies:
        for c <- totals.currencies do
          %{
            currency: c.currency,
            spent: Money.format(c.spent, c.currency),
            received: Money.format(c.received, c.currency)
          }
        end
    }
  end

  def income_expense(report) do
    %{
      from: report.from,
      to: report.to,
      currencies:
        Enum.map(report.currencies, fn c ->
          %{
            currency: c.currency,
            income: breakdown(c.income, c.currency),
            expense: breakdown(c.expense, c.currency),
            net: Money.format(c.net, c.currency)
          }
        end)
    }
  end

  defp breakdown(b, currency) do
    %{
      total: Money.format(b.total, currency),
      categories:
        Enum.map(b.categories, fn c ->
          %{
            category_id: c.category_id,
            name: c.name,
            total: Money.format(c.total, currency),
            subcategories:
              Enum.map(c.subcategories, &%{&1 | total: Money.format(&1.total, currency)})
          }
        end)
    }
  end

  def budget(b) do
    b
    |> Map.take([:id, :category_id, :currency, :updated_by, :updated_at])
    |> Map.merge(%{
      month: Calendar.strftime(b.starts_on, "%Y-%m"),
      amount: Money.format(b.amount, b.currency)
    })
  end

  def category_months(report) do
    %{
      category: category(report.category),
      months:
        Enum.map(report.months, fn m ->
          %{
            month: Calendar.strftime(m.month, "%Y-%m"),
            currencies:
              Enum.map(m.currencies, fn c ->
                %{
                  currency: c.currency,
                  total: Money.format(c.total, c.currency),
                  limit: c.limit && Money.format(c.limit, c.currency)
                }
              end)
          }
        end)
    }
  end

  def budget_report(report) do
    %{
      month: Calendar.strftime(report.month, "%Y-%m"),
      budgets:
        Enum.map(report.budgets, fn b ->
          %{
            category_id: b.category_id,
            name: b.name,
            currency: b.currency,
            limit: Money.format(b.limit, b.currency),
            spent: Money.format(b.spent, b.currency),
            remaining: Money.format(b.remaining, b.currency),
            percent: b.percent
          }
        end)
    }
  end

  def net_worth(report) do
    %{
      on: report.on,
      currencies:
        Enum.map(report.currencies, fn c ->
          %{
            currency: c.currency,
            assets: Money.format(c.assets, c.currency),
            liabilities: Money.format(c.liabilities, c.currency),
            net: Money.format(c.net, c.currency)
          }
        end)
    }
  end

  def net_worth_history(report), do: %{points: Enum.map(report.points, &net_worth/1)}

  def balances(report), do: %{on: report.on, accounts: Enum.map(report.accounts, &account/1)}

  def account_activity(r) do
    currency = r.account.currency

    %{
      account: account(r.account),
      from: r.from,
      to: r.to,
      opening_balance: Money.format(r.opening_balance, currency),
      inflow: Money.format(r.inflow, currency),
      outflow: Money.format(r.outflow, currency),
      closing_balance: Money.format(r.closing_balance, currency)
    }
  end

  @doc """
  Validation errors for the client: per field the stable `code`, its
  details and an English `message`. Clients translate by `code`.
  """
  def validation_errors(errors) do
    Map.new(errors, fn {field, %{code: code} = error} ->
      {field, Map.put(error, :message, ErrorMessages.text(code, error))}
    end)
  end
end
