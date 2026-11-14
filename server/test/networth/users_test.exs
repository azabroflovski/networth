defmodule Networth.UsersTest do
  use Networth.DataCase

  describe "create/1" do
    test "makes the user alone, without a password: the workspace is theirs to make" do
      {:ok, user} = Users.create(%{"email" => "Alice@Example.com", "name" => "A"})

      assert {user.email, user.has_password, user.language} == {"alice@example.com", false, "en"}
      assert Workspaces.list_for_user(user.id) == []
    end

    test "rejects a duplicate email regardless of case, and reports every field" do
      register!("bob@example.com")

      assert {:error, {:invalid, %{"email" => %{code: :already_exists}}}} =
               Users.create(%{"email" => "BOB@example.com", "name" => "Bob"})

      assert {:error,
              {:invalid,
               %{
                 "email" => %{code: :invalid_email},
                 "name" => %{code: :blank},
                 "language" => %{code: :invalid_choice}
               }}} = Users.create(%{"email" => "nope", "name" => " ", "language" => "de"})

      assert %{n: 1} = DB.one("SELECT count(*) AS n FROM users")
    end

    test "concurrent sign-ups with the same email create exactly one user" do
      results =
        1..5
        |> Enum.map(fn _ ->
          Task.async(fn -> Users.create(%{"email" => "race@example.com", "name" => "R"}) end)
        end)
        |> Enum.map(&Task.await/1)

      assert Enum.count(results, &match?({:ok, _}, &1)) == 1
      assert %{n: 1} = DB.one("SELECT count(*) AS n FROM users")
    end
  end
end
