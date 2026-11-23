defmodule Networth.Ledger.SuggestionTest do
  use Networth.DataCase

  setup :ledger_setup

  defp spend!(scope, account, description, attrs \\ %{}) do
    post!(
      scope,
      Map.merge(
        %{
          "type" => "expense",
          "account_id" => account.id,
          "amount" => "1",
          "description" => description
        },
        attrs
      )
    )
  end

  defp accounts(suggestion), do: Enum.map(suggestion.accounts, &{&1.account_id, &1.reason})

  test "the account most used for a description wins over the last one used", %{
    scope: scope,
    cash: cash,
    card: card
  } do
    food = category_id(scope, "Groceries")
    spend!(scope, card, "Кофе", %{"occurred_on" => "2026-10-01", "category_id" => food})
    spend!(scope, card, "Кофе", %{"occurred_on" => "2026-10-02"})
    spend!(scope, cash, "кофе", %{"occurred_on" => "2026-10-03"})

    {:ok, s} = Ledger.suggest(scope, %{"description" => "КОФЕ"})

    assert s.description == "кофе"
    assert s.type == "expense"
    assert s.category_id == nil
    assert [{card.id, "description"}, {cash.id, "description"}] == Enum.take(accounts(s), 2)
  end

  test "an unknown description goes by the category, then by what the member uses", %{
    scope: scope,
    cash: cash,
    card: card,
    usd: usd
  } do
    food = category_id(scope, "Groceries")
    spend!(scope, cash, "Хлеб", %{"category_id" => food})
    spend!(scope, card, "Такси")
    spend!(scope, card, "Метро")

    {:ok, s} = Ledger.suggest(scope, %{"description" => "Молоко", "category_id" => food})

    assert s.description == nil and s.type == nil and s.category_id == nil
    assert accounts(s) == [{cash.id, "category"}, {card.id, "habit"}]

    salary = category_id(scope, "Salary")

    post!(scope, %{
      "type" => "income",
      "account_id" => usd.id,
      "amount" => "100",
      "category_id" => salary
    })

    {:ok, s} = Ledger.suggest(scope, %{"description" => "Аванс", "type" => "income"})
    assert accounts(s) == [{usd.id, "habit"}]
  end

  test "habits are the member's own; closed accounts are not suggested", %{
    scope: scope,
    workspace: workspace,
    cash: cash,
    card: card
  } do
    other = register!()
    {:ok, invitation} = Workspaces.invite(scope, %{"email" => other.user.email})
    {:ok, _} = Workspaces.accept_invitation(other.user, invitation.id)
    {:ok, other_scope} = Workspaces.authorize(other.user.id, workspace.id)

    spend!(other_scope, cash, "Такси")
    spend!(scope, card, "Метро")
    {:ok, s} = Ledger.suggest(other_scope, %{"description" => "Обед"})
    assert accounts(s) == [{cash.id, "habit"}]

    {:ok, _} = Accounts.update(scope, cash.id, %{"archived" => true})
    {:ok, s} = Ledger.suggest(other_scope, %{"description" => "Такси"})
    assert accounts(s) == []
  end

  test "a description is required", %{scope: scope} do
    assert {:error, {:invalid, %{"description" => %{code: :required}}}} =
             Ledger.suggest(scope, %{})
  end
end
