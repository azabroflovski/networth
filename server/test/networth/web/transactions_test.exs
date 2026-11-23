defmodule Networth.Web.TransactionsTest do
  @moduledoc "Posting, editing, deleting and reading operations over HTTP."
  use Networth.ConnCase

  test "end-to-end: register, create accounts, post operations, read balances" do
    {token, ws} = register("e2e@example.com")

    {201, %{"account" => cash}} =
      request(
        :post,
        "/api/workspaces/#{ws}/accounts",
        %{name: "Cash", type: "cash", currency: "UZS", opening_balance: "1000000"},
        token
      )

    assert cash["balance"] == "1000000.00"

    {200, %{"categories" => categories}} =
      request(:get, "/api/workspaces/#{ws}/categories", nil, token)

    food = Enum.find(categories, &(&1["name"] == "Groceries"))["id"]

    {201, %{"transaction" => tx}} =
      request(
        :post,
        "/api/workspaces/#{ws}/transactions",
        %{
          type: "expense",
          account_id: cash["id"],
          amount: "200000",
          category_id: food,
          description: "Groceries"
        },
        token
      )

    assert tx["type"] == "expense"
    assert Enum.map(tx["entries"], & &1["amount"]) == ["200000.00", "-200000.00"]

    {200, %{"account" => %{"balance" => "800000.00"}}} =
      request(:get, "/api/workspaces/#{ws}/accounts/#{cash["id"]}", nil, token)

    path = "/api/workspaces/#{ws}/transactions/#{tx["id"]}"

    {200, %{"transaction" => edited}} =
      request(
        :patch,
        path,
        %{
          version: tx["version"],
          type: "expense",
          account_id: cash["id"],
          amount: "150000",
          category_id: food
        },
        token
      )

    assert edited["version"] == tx["version"] + 1
    assert edited["description"] == "Groceries"
    assert edited["updated_at"]

    {200, %{"account" => %{"balance" => "850000.00"}}} =
      request(:get, "/api/workspaces/#{ws}/accounts/#{cash["id"]}", nil, token)

    {200, %{"transactions" => [listed], "next_cursor" => nil}} =
      request(:get, "/api/workspaces/#{ws}/transactions?type=expense", nil, token)

    assert listed["id"] == tx["id"]
    refute Map.has_key?(listed, "reverses_id")
  end

  test "stale edits, delete and adjust over HTTP" do
    {token, ws} = register("ux@example.com")

    {201, %{"account" => cash}} =
      request(
        :post,
        "/api/workspaces/#{ws}/accounts",
        %{name: "C", type: "cash", currency: "USD", opening_balance: "100"},
        token
      )

    txs = "/api/workspaces/#{ws}/transactions"

    {201, %{"transaction" => tx}} =
      request(:post, txs, %{type: "expense", account_id: cash["id"], amount: "30"}, token)

    path = "#{txs}/#{tx["id"]}"
    assert {200, _} = request(:patch, path, %{version: tx["version"], description: "a"}, token)

    assert {409, %{"error" => "stale"}} =
             request(:patch, path, %{version: tx["version"], description: "b"}, token)

    assert {409, %{"error" => "stale"}} =
             request(:delete, "#{path}?version=#{tx["version"]}", nil, token)

    assert {204, nil} = request(:delete, path, %{version: tx["version"] + 1}, token)
    assert {404, _} = request(:delete, path, %{version: tx["version"] + 1}, token)

    assert {200, %{"transactions" => [%{"type" => "opening_balance"}]}} =
             request(:get, txs, nil, token)

    set = "/api/workspaces/#{ws}/accounts/#{cash["id"]}/balance"

    assert {200, %{"balance_change" => %{"transaction" => %{"type" => "adjustment"}}}} =
             request(:post, set, %{balance: "95.50", note: "Counted"}, token)

    assert {200, %{"balance_change" => %{"transaction" => nil}}} =
             request(:post, set, %{balance: "95.50"}, token)

    assert {200, %{"account" => %{"balance" => "95.50"}}} =
             request(:get, "/api/workspaces/#{ws}/accounts/#{cash["id"]}", nil, token)
  end

  test "editing a description and reading its history" do
    {token, ws} = register("edit@example.com")

    {201, %{"account" => cash}} =
      request(
        :post,
        "/api/workspaces/#{ws}/accounts",
        %{name: "C", type: "cash", currency: "USD"},
        token
      )

    {201, %{"transaction" => tx}} =
      request(
        :post,
        "/api/workspaces/#{ws}/transactions",
        %{type: "expense", account_id: cash["id"], amount: "5", description: "Cofee"},
        token
      )

    path = "/api/workspaces/#{ws}/transactions/#{tx["id"]}"

    assert {200, %{"transaction" => %{"description" => "Coffee"}}} =
             request(:patch, path, %{version: tx["version"], description: "Coffee"}, token)

    assert {422, %{"errors" => %{"amount" => %{"code" => "requires_type"}}}} =
             request(:patch, path, %{version: tx["version"] + 1, amount: "6"}, token)

    assert {200,
            %{
              "events" => [
                %{"action" => "transaction.updated", "changes" => changes} | _
              ]
            }} =
             request(:get, "/api/workspaces/#{ws}/activity?subject_id=#{tx["id"]}", nil, token)

    assert changes == %{"description" => ["Cofee", "Coffee"]}
  end

  test "exchange details are rendered with currencies and rate" do
    {token, ws} = register("fx@example.com")

    {201, %{"account" => usd}} =
      request(
        :post,
        "/api/workspaces/#{ws}/accounts",
        %{name: "USD", type: "cash", currency: "USD", opening_balance: "100"},
        token
      )

    {201, %{"account" => uzs}} =
      request(
        :post,
        "/api/workspaces/#{ws}/accounts",
        %{name: "UZS", type: "card", currency: "UZS"},
        token
      )

    {201, %{"transaction" => tx}} =
      request(
        :post,
        "/api/workspaces/#{ws}/transactions",
        %{
          type: "exchange",
          from_account_id: usd["id"],
          from_amount: "100",
          to_account_id: uzs["id"],
          to_amount: "1270000"
        },
        token
      )

    assert tx["exchange"] == %{
             "from_account_id" => usd["id"],
             "from_amount" => "100.00",
             "from_currency" => "USD",
             "to_account_id" => uzs["id"],
             "to_amount" => "1270000.00",
             "to_currency" => "UZS",
             "rate" => "12700",
             "fee_amount" => "0.00"
           }
  end

  test "a batch posts all operations or none" do
    {token, ws} = register("batch@example.com")

    {201, %{"account" => cash}} =
      request(
        :post,
        "/api/workspaces/#{ws}/accounts",
        %{name: "Cash", type: "cash", currency: "UZS", opening_balance: "1000000"},
        token
      )

    path = "/api/workspaces/#{ws}/transactions/batch"
    item = &%{type: "expense", account_id: cash["id"], amount: &1}

    {422, %{"errors" => %{"transactions.1.amount" => %{"code" => "not_positive"}}}} =
      request(:post, path, %{transactions: [item.("100"), item.("0")]}, token)

    {201, %{"transactions" => [%{"type" => "expense"}, %{"type" => "expense"}]}} =
      request(:post, path, %{transactions: [item.("100"), item.("200")]}, token)

    {200, %{"account" => %{"balance" => "999700.00"}}} =
      request(:get, "/api/workspaces/#{ws}/accounts/#{cash["id"]}", nil, token)
  end

  test "totals of what the filters find, as decimal strings" do
    {token, ws} = register("totals@example.com")

    {201, %{"account" => cash}} =
      request(
        :post,
        "/api/workspaces/#{ws}/accounts",
        %{name: "Cash", type: "cash", currency: "UZS", opening_balance: "1000000"},
        token
      )

    for {type, amount, description} <- [
          {"expense", "30000", "Coffee"},
          {"expense", "45000", "Coffee beans"},
          {"income", "500000", "Salary"}
        ] do
      {201, _} =
        request(
          :post,
          "/api/workspaces/#{ws}/transactions",
          %{type: type, account_id: cash["id"], amount: amount, description: description},
          token
        )
    end

    path = "/api/workspaces/#{ws}/transactions/totals"

    assert {200, %{"totals" => %{"count" => 2, "currencies" => [coffee]}}} =
             request(:get, path <> "?q=coffee", nil, token)

    assert coffee == %{"currency" => "UZS", "spent" => "75000.00", "received" => "0.00"}

    assert {200, %{"totals" => %{"count" => 4, "currencies" => [all]}}} =
             request(:get, path, nil, token)

    assert all["received"] == "500000.00"
    assert {422, _} = request(:get, path <> "?from=yesterday", nil, token)

    suggestion = "/api/workspaces/#{ws}/transactions/suggestion"

    assert {200, %{"suggestion" => suggested}} =
             request(:get, suggestion <> "?description=coffee", nil, token)

    assert suggested == %{
             "description" => "Coffee",
             "type" => "expense",
             "category_id" => nil,
             "accounts" => [%{"account_id" => cash["id"], "reason" => "description"}]
           }

    assert {422, _} = request(:get, suggestion, nil, token)
  end
end
