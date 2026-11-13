defmodule Networth.Web.AccountsTest do
  @moduledoc "Accounts over HTTP."
  use Networth.ConnCase

  test "an account opened by mistake is deleted; one in use is not" do
    {token, ws} = register("accounts@example.com")

    create = fn name ->
      {201, %{"account" => account}} =
        request(
          :post,
          "/api/workspaces/#{ws}/accounts",
          %{name: name, type: "cash", currency: "UZS", opening_balance: "1000"},
          token
        )

      account["id"]
    end

    typo = create.("Typo")
    assert {204, _} = request(:delete, "/api/workspaces/#{ws}/accounts/#{typo}", nil, token)
    assert {404, _} = request(:get, "/api/workspaces/#{ws}/accounts/#{typo}", nil, token)

    cash = create.("Cash")

    {201, _} =
      request(
        :post,
        "/api/workspaces/#{ws}/transactions",
        %{type: "expense", account_id: cash, amount: "5"},
        token
      )

    assert {409, %{"error" => "account_in_use"}} =
             request(:delete, "/api/workspaces/#{ws}/accounts/#{cash}", nil, token)
  end
end
