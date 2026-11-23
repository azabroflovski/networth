defmodule Networth.Web.WorkspacesTest do
  @moduledoc "Workspace access, invitations and members over HTTP."
  use Networth.ConnCase

  test "another user's workspace looks nonexistent" do
    {_alice, alice_ws} = register("alice@example.com")
    {bob, _} = register("bob@example.com")

    assert {404, %{"error" => "not_found"}} =
             request(:get, "/api/workspaces/#{alice_ws}/accounts", nil, bob)

    assert {404, _} =
             request(:post, "/api/workspaces/#{alice_ws}/transactions", %{type: "income"}, bob)
  end

  test "a new workspace starts with categories in the language asked for" do
    {alice, _} = register("alice@example.com")

    assert {201, %{"workspace" => %{"id" => id}}} =
             request(:post, "/api/workspaces", %{name: "Семья", language: "ru"}, alice)

    assert {200, %{"categories" => categories}} =
             request(:get, "/api/workspaces/#{id}/categories", nil, alice)

    assert Enum.any?(categories, &(&1["name"] == "Продукты"))

    assert {422, %{"error" => "invalid", "errors" => %{"language" => _}}} =
             request(:post, "/api/workspaces", %{name: "X", language: "de"}, alice)
  end

  test "a new workspace starts with what was set up, or not at all" do
    {alice, _} = register("alice@example.com")

    body = %{
      name: "Дом",
      accounts: [
        %{type: "cash", name: "Наличные", currency: "UZS", opening_balance: "1000"},
        %{type: "card", name: "Карта", currency: "UZS"}
      ]
    }

    assert {201, %{"workspace" => %{"id" => id}}} = request(:post, "/api/workspaces", body, alice)

    assert {200, %{"accounts" => accounts}} =
             request(:get, "/api/workspaces/#{id}/accounts", nil, alice)

    assert accounts |> Enum.map(&{&1["name"], &1["balance"]}) |> Enum.sort() ==
             [{"Карта", "0.00"}, {"Наличные", "1000.00"}]

    bad = %{body | accounts: [%{type: "cash", currency: "UZS"}]}

    assert {422, %{"errors" => %{"accounts.0.name" => _}}} =
             request(:post, "/api/workspaces", bad, alice)
  end

  test "invitation flow over HTTP" do
    {alice, _} = register("alice@example.com")
    {bob, _} = register("bob@example.com")

    {201, %{"workspace" => %{"id" => family}}} =
      request(:post, "/api/workspaces", %{name: "Family"}, alice)

    {201, %{"invitation" => %{"id" => inv}}} =
      request(:post, "/api/workspaces/#{family}/invitations", %{email: "bob@example.com"}, alice)

    assert {200, %{"invitations" => [%{"id" => ^inv, "workspace_name" => "Family"} = listed]}} =
             request(:get, "/api/invitations", nil, bob)

    assert is_binary(listed["invited_by_name"])

    assert {200, %{"workspace" => %{"id" => ^family, "role" => "member"}}} =
             request(:post, "/api/invitations/#{inv}/accept", nil, bob)

    assert {403, _} =
             request(
               :post,
               "/api/workspaces/#{family}/invitations",
               %{email: "c@example.com"},
               bob
             )

    assert {200, %{"members" => [_, _]}} =
             request(:get, "/api/workspaces/#{family}/members", nil, bob)
  end

  test "declining an invitation drops it; only its addressee can" do
    {alice, _} = register("alice@example.com")
    {bob, _} = register("bob@example.com")

    {201, %{"workspace" => %{"id" => family}}} =
      request(:post, "/api/workspaces", %{name: "Family"}, alice)

    {201, %{"invitation" => %{"id" => inv}}} =
      request(:post, "/api/workspaces/#{family}/invitations", %{email: "bob@example.com"}, alice)

    assert {404, _} = request(:post, "/api/invitations/#{inv}/decline", nil, alice)
    assert {204, _} = request(:post, "/api/invitations/#{inv}/decline", nil, bob)
    assert {200, %{"invitations" => []}} = request(:get, "/api/invitations", nil, bob)
    assert {404, _} = request(:post, "/api/invitations/#{inv}/accept", nil, bob)
    assert {404, _} = request(:post, "/api/invitations/#{inv}/decline", nil, bob)

    assert {200, %{"invitations" => []}} =
             request(:get, "/api/workspaces/#{family}/invitations", nil, alice)
  end

  test "member management over HTTP" do
    {alice, _} = register("alice@example.com")
    {bob, _} = register("bob@example.com")

    {201, %{"workspace" => %{"id" => family}}} =
      request(:post, "/api/workspaces", %{name: "Family"}, alice)

    {201, %{"invitation" => %{"id" => inv}}} =
      request(:post, "/api/workspaces/#{family}/invitations", %{email: "bob@example.com"}, alice)

    {200, _} = request(:post, "/api/invitations/#{inv}/accept", nil, bob)

    {200, %{"members" => members}} =
      request(:get, "/api/workspaces/#{family}/members", nil, alice)

    ids = Map.new(members, &{&1["email"], &1["user_id"]})
    members_path = "/api/workspaces/#{family}/members"

    assert {409, %{"error" => "last_owner"}} =
             request(:delete, "#{members_path}/#{ids["alice@example.com"]}", nil, alice)

    assert {200, %{"member" => %{"role" => "owner"}}} =
             request(:patch, "#{members_path}/#{ids["bob@example.com"]}", %{role: "owner"}, alice)

    assert {204, nil} =
             request(:delete, "#{members_path}/#{ids["alice@example.com"]}", nil, alice)

    assert {404, _} = request(:get, "/api/workspaces/#{family}", nil, alice)

    assert {200, %{"members" => [%{"email" => "bob@example.com", "role" => "owner"}]}} =
             request(:get, members_path, nil, bob)
  end
end
