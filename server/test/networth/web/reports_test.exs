defmodule Networth.Web.ReportsTest do
  @moduledoc "Reports and budgets over HTTP."
  use Networth.ConnCase

  test "reports" do
    {token, ws} = register("reports@example.com")

    {201, %{"account" => cash}} =
      request(
        :post,
        "/api/workspaces/#{ws}/accounts",
        %{
          name: "Cash",
          type: "cash",
          currency: "UZS",
          opening_balance: "1000",
          opened_on: "2026-10-01"
        },
        token
      )

    {201, _} =
      request(
        :post,
        "/api/workspaces/#{ws}/transactions",
        %{type: "expense", account_id: cash["id"], amount: "250.50", occurred_on: "2026-10-05"},
        token
      )

    period = "from=2026-10-01&to=2026-10-31"

    assert {200, %{"report" => %{"currencies" => [uzs]}}} =
             request(:get, "/api/workspaces/#{ws}/reports/income-expense?#{period}", nil, token)

    assert %{
             "currency" => "UZS",
             "net" => "-250.50",
             "expense" => %{
               "total" => "250.50",
               "categories" => [%{"category_id" => nil, "total" => "250.50"}]
             },
             "income" => %{"total" => "0.00", "recurring" => "0.00", "categories" => []}
           } = uzs

    only = "#{period}&account_ids[]=#{cash["id"]}"

    assert {200, %{"report" => %{"currencies" => [%{"expense" => %{"total" => "250.50"}}]}}} =
             request(:get, "/api/workspaces/#{ws}/reports/income-expense?#{only}", nil, token)

    assert {200, %{"report" => %{"currencies" => [net_worth], "total" => total}}} =
             request(:get, "/api/workspaces/#{ws}/reports/net-worth?on=2026-10-04", nil, token)

    # The workspace was made without accounts: its base currency is the
    # dollar, and without rates the sum is left out of the total.
    assert %{"currency" => "USD", "amount" => "0.00", "missing" => ["UZS"], "rates" => []} = total
    assert [%{"currency" => "UZS", "converted" => nil}] = total["parts"]

    assert {200, %{"report" => %{"total" => %{"currency" => "UZS", "amount" => "1000.00"}}}} =
             request(
               :get,
               "/api/workspaces/#{ws}/reports/net-worth?on=2026-10-04&in=uzs",
               nil,
               token
             )

    assert net_worth == %{
             "currency" => "UZS",
             "assets" => "1000.00",
             "liabilities" => "0.00",
             "owed" => "0.00",
             "net" => "1000.00"
           }

    {200, %{"categories" => categories}} =
      request(:get, "/api/workspaces/#{ws}/categories", nil, token)

    food = Enum.find(categories, &(&1["name"] == "Groceries"))
    by_month = "/api/workspaces/#{ws}/reports/categories/#{food["id"]}?months=1&to=2026-10-31"

    assert {200, %{"report" => %{"category" => %{"name" => "Groceries"}, "months" => [october]}}} =
             request(:get, by_month, nil, token)

    assert october == %{"month" => "2026-10", "currencies" => []}

    assert {404, _} =
             request(
               :get,
               "/api/workspaces/#{ws}/reports/categories/01900000-0000-7000-8000-000000000000",
               nil,
               token
             )

    history = "/api/workspaces/#{ws}/reports/net-worth/history?months=2&to=2026-10-04"

    assert {200, %{"report" => %{"points" => [september, october]}}} =
             request(:get, history, nil, token)

    assert september["on"] == "2026-09-30"
    assert %{"on" => "2026-10-04", "currencies" => [^net_worth], "total" => ^total} = october

    assert {200,
            %{"report" => %{"on" => "2026-10-04", "accounts" => [%{"balance" => "1000.00"}]}}} =
             request(:get, "/api/workspaces/#{ws}/reports/balances?on=2026-10-04", nil, token)

    assert {200, %{"activity" => activity}} =
             request(
               :get,
               "/api/workspaces/#{ws}/accounts/#{cash["id"]}/activity?#{period}",
               nil,
               token
             )

    assert Map.take(activity, ~w(opening_balance inflow outflow closing_balance)) == %{
             "opening_balance" => "0.00",
             "inflow" => "1000.00",
             "outflow" => "250.50",
             "closing_balance" => "749.50"
           }

    assert {422, %{"errors" => %{"from" => _}}} =
             request(:get, "/api/workspaces/#{ws}/reports/income-expense", nil, token)
  end

  test "budgets over HTTP" do
    {token, ws} = register("budget@example.com")

    {201, %{"account" => cash}} =
      request(
        :post,
        "/api/workspaces/#{ws}/accounts",
        %{name: "C", type: "cash", currency: "UZS"},
        token
      )

    {200, %{"categories" => categories}} =
      request(:get, "/api/workspaces/#{ws}/categories", nil, token)

    food = Enum.find(categories, &(&1["name"] == "Groceries"))["id"]

    assert {200, %{"budget" => %{"month" => "2026-11", "amount" => "500.00"}}} =
             request(
               :put,
               "/api/workspaces/#{ws}/budgets",
               %{category_id: food, currency: "UZS", amount: "500", month: "2026-11"},
               token
             )

    {201, _} =
      request(
        :post,
        "/api/workspaces/#{ws}/transactions",
        %{
          type: "expense",
          account_id: cash["id"],
          amount: "125",
          category_id: food,
          occurred_on: "2026-11-02"
        },
        token
      )

    assert {200, %{"report" => %{"month" => "2026-11", "budgets" => [budget]}}} =
             request(:get, "/api/workspaces/#{ws}/reports/budget?month=2026-11", nil, token)

    assert budget == %{
             "category_id" => food,
             "name" => "Groceries",
             "currency" => "UZS",
             "limit" => "500.00",
             "spent" => "125.00",
             "remaining" => "375.00",
             "percent" => 25
           }
  end
end
