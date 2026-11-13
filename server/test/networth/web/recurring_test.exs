defmodule Networth.Web.RecurringTest do
  @moduledoc "Recurring operations over HTTP: templates, due dates, paying and skipping."
  use Networth.ConnCase

  test "create, list what is due, pay, skip, edit and delete" do
    {token, ws} = register("recurring@example.com")
    base = "/api/workspaces/#{ws}"

    {201, %{"account" => card}} =
      request(:post, "#{base}/accounts", %{name: "Card", type: "card", currency: "UZS"}, token)

    {201, %{"recurring" => netflix}} =
      request(
        :post,
        "#{base}/recurring",
        %{
          type: "expense",
          account_id: card["id"],
          amount: "120000",
          description: "Netflix",
          anchor_on: "2026-01-31"
        },
        token
      )

    assert %{"amount" => "120000.00", "next_due_on" => "2026-01-31", "unit" => "month"} = netflix

    {200, %{"due" => due}} = request(:get, "#{base}/recurring/due?to=2026-02-28", nil, token)
    assert Enum.map(due, & &1["due_on"]) == ["2026-01-31", "2026-02-28"]

    {201, %{"transaction" => %{"description" => "Netflix"}}} =
      request(:post, "#{base}/recurring/#{netflix["id"]}/pay", %{due_on: "2026-01-31"}, token)

    {422, %{"errors" => %{"due_on" => %{"code" => "not_due"}}}} =
      request(:post, "#{base}/recurring/#{netflix["id"]}/pay", %{due_on: "2026-01-31"}, token)

    {200, %{"recurring" => %{"next_due_on" => "2026-03-31"}}} =
      request(:post, "#{base}/recurring/#{netflix["id"]}/skip", %{due_on: "2026-02-28"}, token)

    {200, %{"recurring" => %{"next_due_on" => "2026-02-28", "last_skipped" => false}}} =
      request(:delete, "#{base}/recurring/#{netflix["id"]}/skips/2026-02-28", nil, token)

    {200, %{"recurring" => %{"last_skipped" => true}}} =
      request(:post, "#{base}/recurring/#{netflix["id"]}/skip", %{due_on: "2026-02-28"}, token)

    {409, %{"error" => "stale"}} =
      request(:patch, "#{base}/recurring/#{netflix["id"]}", %{version: 0, amount: "1"}, token)

    {200, %{"recurring" => %{"amount" => "130000.00"}}} =
      request(
        :patch,
        "#{base}/recurring/#{netflix["id"]}",
        %{version: netflix["version"], amount: "130000"},
        token
      )

    {204, _} = request(:delete, "#{base}/recurring/#{netflix["id"]}", nil, token)
    {200, %{"recurring" => []}} = request(:get, "#{base}/recurring", nil, token)

    {200, %{"account" => %{"balance" => "-120000.00"}}} =
      request(:get, "#{base}/accounts/#{card["id"]}", nil, token)
  end
end
