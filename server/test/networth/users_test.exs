defmodule Networth.UsersTest do
  use Networth.DataCase

  describe "register/1" do
    test "returns a working token" do
      {:ok, %{user: user, token: token}} =
        Users.register(%{"email" => "t@example.com", "name" => "T", "password" => "password1"})

      assert Users.get_session(token).user.id == user.id
    end

    test "creates the user with a personal workspace they own" do
      %{user: user, workspace: workspace} = register!("Alice@Example.com")

      assert user.email == "alice@example.com"
      assert workspace.name == "Personal"
      assert [%{id: id, role: "owner"}] = Workspaces.list_for_user(user.id)
      assert id == workspace.id
    end

    test "seeds default expense and income categories into the personal workspace" do
      %{scope: scope} = register!()
      categories = Categories.list(scope)

      assert Enum.any?(
               categories,
               &(&1.name == "Groceries" and &1.kind == "expense" and &1.system)
             )

      assert Enum.any?(categories, &(&1.name == "Salary" and &1.kind == "income" and &1.system))
    end

    test "the personal workspace and its categories speak the language registered in" do
      {:ok, %{user: user, workspace: workspace}} =
        Users.register(%{
          "email" => "ru@example.com",
          "name" => "Р",
          "password" => "password1",
          "language" => "ru"
        })

      assert workspace.name == "Личное"
      {:ok, scope} = Workspaces.authorize(user.id, workspace.id)
      categories = Networth.Categories.list(scope)
      transport = Enum.find(categories, &(&1.name == "Транспорт" and &1.kind == "expense"))
      children = categories |> Enum.filter(&(&1.parent_id == transport.id)) |> Enum.map(& &1.name)

      assert Enum.sort(children) == ["Общественный", "Такси", "Топливо"]
      assert Enum.any?(categories, &(&1.name == "Зарплата" and &1.kind == "income"))
      # A gift given and a gift got are two categories, one of each kind.
      assert categories
             |> Enum.filter(&(&1.name == "Подарки"))
             |> Enum.map(& &1.kind)
             |> Enum.sort() ==
               ["expense", "income"]
    end

    test "rejects a duplicate email regardless of case and leaves nothing behind" do
      register!("bob@example.com")

      assert {:error, {:invalid, %{"email" => %{code: :already_exists}}}} =
               Users.register(%{
                 "email" => "BOB@example.com",
                 "name" => "Bob",
                 "password" => "password1"
               })

      assert %{n: 1} = DB.one("SELECT count(*) AS n FROM workspaces")
    end

    test "reports every invalid field at once" do
      assert {:error, {:invalid, errors}} =
               Users.register(%{"email" => "nope", "name" => " ", "password" => "short"})

      assert %{
               "email" => %{code: :invalid_email},
               "name" => %{code: :blank},
               "password" => %{code: :invalid_length, min: 8, max: 256}
             } = errors
    end

    test "validates input" do
      assert {:error, {:invalid, %{"email" => _}}} =
               Users.register(%{"email" => "nope", "name" => "X", "password" => "password1"})

      assert {:error, {:invalid, %{"password" => _}}} =
               Users.register(%{"email" => "a@b.c", "name" => "X", "password" => "short"})

      assert {:error, {:invalid, %{"name" => _}}} =
               Users.register(%{"email" => "a@b.c", "name" => " ", "password" => "password1"})
    end

    test "concurrent registrations with the same email create exactly one user" do
      results =
        1..5
        |> Enum.map(fn _ ->
          Task.async(fn ->
            Users.register(%{
              "email" => "race@example.com",
              "name" => "R",
              "password" => "password1"
            })
          end)
        end)
        |> Enum.map(&Task.await/1)

      assert Enum.count(results, &match?({:ok, _}, &1)) == 1
      assert %{n: 1} = DB.one("SELECT count(*) AS n FROM users")
      assert %{n: 1} = DB.one("SELECT count(*) AS n FROM workspaces")
    end
  end

  describe "authentication" do
    test "authenticates with the right password only" do
      register!("carol@example.com")

      assert {:ok, %{email: "carol@example.com"}} =
               Users.authenticate(" Carol@example.com", "correct horse")

      assert {:error, :invalid_credentials} = Users.authenticate("carol@example.com", "wrong")

      assert {:error, :invalid_credentials} =
               Users.authenticate("nobody@example.com", "correct horse")
    end

    test "a session's token resolves to the user until the session ends" do
      %{user: user} = register!()
      token = Users.create_session(user.id, %{user_agent: "Firefox", ip: "10.0.0.1"})

      assert %{id: id, user: %{id: user_id}} = Users.get_session(token)
      assert user_id == user.id
      assert Users.get_session("bogus") == nil

      :ok = Users.delete_session(id)
      assert Users.get_session(token) == nil
    end

    test "expired sessions are rejected and deleted by the cleanup" do
      %{user: user} = register!()
      expired = Users.create_session(user.id)
      live = Users.create_session(user.id)

      DB.query!(
        "UPDATE user_sessions SET expires_at = now() - interval '1 second' WHERE token_hash = $1",
        [:crypto.hash(:sha256, expired)]
      )

      assert Users.get_session(expired) == nil
      assert Users.delete_expired_sessions() == 1
      assert Users.get_session(live)
    end

    test "being seen is recorded at most every few minutes" do
      %{user: user} = register!()
      token = Users.create_session(user.id)
      DB.query!("UPDATE user_sessions SET last_seen_at = now() - interval '1 hour'")
      %{id: id} = Users.get_session(token)

      assert %{seen: true} =
               DB.one(
                 "SELECT last_seen_at > now() - interval '1 minute' AS seen FROM user_sessions WHERE id = $1",
                 [id]
               )
    end
  end

  describe "sessions" do
    setup do
      %{user: user} = register!()
      phone = Users.create_session(user.id, %{user_agent: "Safari iPhone", ip: "10.0.0.2"})
      laptop = Users.create_session(user.id, %{user_agent: "Chrome Mac", ip: "10.0.0.3"})
      %{user: user, phone: Users.get_session(phone).id, laptop: Users.get_session(laptop).id}
    end

    test "are listed with the device, the current one first", ctx do
      assert [%{id: first, current: true, user_agent: "Chrome Mac"} | rest] =
               Users.list_sessions(ctx.user, ctx.laptop)

      assert first == ctx.laptop
      assert Enum.any?(rest, &(&1.id == ctx.phone and &1.ip == "10.0.0.2" and not &1.current))
    end

    test "another device can be signed out, not the current one", ctx do
      assert :ok = Users.end_session(ctx.user, ctx.phone, ctx.laptop)
      refute Enum.any?(Users.list_sessions(ctx.user, ctx.laptop), &(&1.id == ctx.phone))

      assert {:error, {:invalid, %{"id" => %{code: :current_session}}}} =
               Users.end_session(ctx.user, ctx.laptop, ctx.laptop)

      assert {:error, :not_found} = Users.end_session(ctx.user, ctx.phone, ctx.laptop)
    end

    test "nobody ends someone else's session", ctx do
      %{user: other} = register!()
      assert {:error, :not_found} = Users.end_session(other, ctx.phone, nil)
      assert Enum.any?(Users.list_sessions(ctx.user, ctx.laptop), &(&1.id == ctx.phone))
    end

    test "every other device can be signed out at once", ctx do
      assert Users.end_other_sessions(ctx.user, ctx.laptop) >= 2
      assert [%{id: id}] = Users.list_sessions(ctx.user, ctx.laptop)
      assert id == ctx.laptop
    end
  end

  describe "login/3" do
    @ip {10, 0, 0, 1}

    setup do
      register!("dave@example.com")
      :ok
    end

    test "returns the user and a working token" do
      assert {:ok, %{user: %{email: "dave@example.com"}, token: token}} =
               Users.login("dave@example.com", "correct horse", @ip)

      assert %{user: %{email: "dave@example.com"}} = Users.get_session(token)
    end

    test "locks an email after 5 failed attempts, even for the right password" do
      for _ <- 1..5,
          do:
            assert(
              Users.login("dave@example.com", "wrong", @ip) == {:error, :invalid_credentials}
            )

      assert {:error, {:rate_limited, retry_after}} =
               Users.login("Dave@Example.com", "correct horse", @ip)

      assert retry_after > 0

      # Another account is not affected.
      register!("erin@example.com")
      assert {:ok, %{user: _, token: _}} = Users.login("erin@example.com", "correct horse", @ip)
    end

    test "a successful login resets the failure count" do
      for _ <- 1..4, do: Users.login("dave@example.com", "wrong", @ip)
      assert {:ok, %{user: _, token: _}} = Users.login("dave@example.com", "correct horse", @ip)
      for _ <- 1..4, do: Users.login("dave@example.com", "wrong", @ip)

      assert {:ok, %{user: _, token: _}} = Users.login("dave@example.com", "correct horse", @ip)
    end

    test "limits all attempts from one address" do
      for i <- 1..20, do: Users.login("nobody#{i}@example.com", "x", @ip)

      assert {:error, {:rate_limited, _}} = Users.login("dave@example.com", "correct horse", @ip)

      assert {:ok, %{user: _, token: _}} =
               Users.login("dave@example.com", "correct horse", {10, 0, 0, 2})
    end
  end
end
