defmodule Networth.Workspaces.SetupTest do
  use Networth.DataCase

  alias Networth.{Accounts, DB}

  defp create(user, setup) do
    Workspaces.create(
      user.id,
      Map.merge(%{"name" => "Home", "timezone" => "Asia/Tashkent", "language" => "en"}, setup)
    )
  end

  test "a workspace starts with its accounts and their balances, each in the log" do
    %{user: user} = register!()

    assert {:ok, ws} =
             create(user, %{
               "accounts" => [
                 %{
                   "type" => "cash",
                   "name" => "Cash",
                   "currency" => "UZS",
                   "opening_balance" => "300000"
                 },
                 %{
                   "type" => "credit_card",
                   "name" => "Visa",
                   "currency" => "USD",
                   "opening_balance" => "20"
                 },
                 %{"type" => "card", "name" => "Card", "currency" => "UZS"}
               ]
             })

    {:ok, scope} = Workspaces.authorize(user.id, ws.id)
    balances = scope |> Accounts.list() |> Map.new(&{&1.name, &1.balance})
    # A credit card's balance is what is owed on it (its natural sign).
    assert balances == %{"Cash" => 30_000_000, "Visa" => 2000, "Card" => 0}

    created =
      DB.all("SELECT action FROM activity_log WHERE workspace_id = $1", [ws.id])
      |> Enum.count(&(&1.action == "account.created"))

    assert created == 3
  end

  test "an invalid account makes nothing and names itself" do
    %{user: user} = register!()
    before = Workspaces.list_for_user(user.id)
    cash = %{"type" => "cash", "name" => "Cash", "currency" => "UZS"}

    assert {:error, {:invalid, %{"accounts.1.opening_balance" => %{code: :invalid_amount}}}} =
             create(user, %{
               "accounts" => [
                 cash,
                 %{cash | "name" => "Card"} |> Map.put("opening_balance", "abc")
               ]
             })

    assert {:error, {:invalid, %{"accounts.1.name" => %{code: :duplicate}}}} =
             create(user, %{"accounts" => [cash, %{cash | "name" => " cash "}]})

    assert {:error, {:invalid, %{"accounts.0.type" => %{code: :invalid_choice}}}} =
             create(user, %{"accounts" => [%{cash | "type" => "person"}]})

    assert {:error, {:invalid, %{"accounts" => %{code: :not_list}}}} =
             create(user, %{"accounts" => "cash"})

    assert Workspaces.list_for_user(user.id) == before
  end
end
