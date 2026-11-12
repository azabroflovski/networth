defmodule Networth.PeopleTest do
  use Networth.DataCase

  alias Networth.People

  setup do
    register!()
  end

  test "a person's debts are accounts, one per kind and currency, named after them", %{
    scope: scope
  } do
    sasha = person!(scope, "Sasha")
    uzs = debt!(scope, "lent", "UZS", sasha)
    usd = debt!(scope, "lent", "USD", sasha)
    owed = debt!(scope, "borrowed", "UZS", sasha)

    assert {uzs.name, usd.name, owed.name} == {"Sasha", "Sasha", "Sasha"}
    assert Enum.uniq([uzs.id, usd.id, owed.id]) |> length() == 3

    # Asking again for the same kind and currency returns the open account.
    assert {:ok, again} =
             Accounts.create(scope, %{
               "type" => "lent",
               "currency" => "UZS",
               "person_id" => sasha.id
             })

    assert again.id == uzs.id
  end

  test "renaming the person renames their accounts; the account itself cannot be renamed", %{
    scope: scope
  } do
    sasha = person!(scope, "Sasha")
    account = debt!(scope, "lent", "UZS", sasha)

    assert {:ok, %{name: "Sasha work", description: "pays after payday"}} =
             People.update(scope, sasha.id, %{
               "name" => "Sasha work",
               "description" => "pays after payday"
             })

    assert {:ok, %{name: "Sasha work"}} = Accounts.get(scope, account.id)

    assert {:error, {:invalid, %{"name" => %{code: :managed_by_person}}}} =
             Accounts.update(scope, account.id, %{"name" => "Other"})

    assert {:ok, %{description: "IOU"}} =
             Accounts.update(scope, account.id, %{"description" => "IOU"})
  end

  test "debt accounts need a person of the workspace; other accounts need a name", %{
    scope: scope
  } do
    assert {:error, {:invalid, %{"person_id" => %{code: :required}}}} =
             Accounts.create(scope, %{"type" => "lent", "currency" => "UZS"})

    %{scope: other} = register!()
    stranger = person!(other, "Stranger")

    assert {:error, {:invalid, %{"person_id" => %{code: :not_found}}}} =
             Accounts.create(scope, %{
               "type" => "lent",
               "currency" => "UZS",
               "person_id" => stranger.id
             })

    assert {:error, {:invalid, %{"name" => %{code: :required}}}} =
             Accounts.create(scope, %{"type" => "cash", "currency" => "UZS"})
  end

  test "names are unique without case; another workspace may reuse them", %{scope: scope} do
    person!(scope, "Sasha")

    assert {:error, {:invalid, %{"name" => %{code: :already_exists}}}} =
             People.create(scope, %{"name" => "sasha"})

    %{scope: other} = register!()
    assert {:ok, _} = People.create(other, %{"name" => "Sasha"})
    assert [%{name: "Sasha"}] = People.list(scope)
  end

  @tag capture_log: true
  test "the database ties debt accounts to people", %{scope: scope} do
    sasha = person!(scope, "Sasha")

    insert = fn type, person_id ->
      DB.query(
        "INSERT INTO accounts (workspace_id, name, type, currency, person_id) VALUES ($1, 'x', $2, 'UZS', $3)",
        [scope.workspace_id, type, person_id]
      )
    end

    assert {:error, %Postgrex.Error{postgres: %{code: :check_violation}}} = insert.("lent", nil)

    assert {:error, %Postgrex.Error{postgres: %{code: :check_violation}}} =
             insert.("cash", sasha.id)

    assert {:ok, _} = insert.("lent", sasha.id)

    assert {:error, %Postgrex.Error{postgres: %{code: :unique_violation}}} =
             insert.("lent", sasha.id)
  end

  test "people changes are in the activity log", %{scope: scope} do
    sasha = person!(scope, "Sasha")
    {:ok, _} = People.update(scope, sasha.id, %{"name" => "Sasha work"})

    {:ok, %{events: [updated, created | _]}} = Networth.Activity.list(scope)
    assert created.action == "person.created"
    assert updated.action == "person.updated"
    assert updated.changes == %{"name" => ["Sasha", "Sasha work"]}
  end
end
