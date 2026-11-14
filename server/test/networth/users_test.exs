defmodule Networth.UsersTest do
  use Networth.DataCase

  describe "create/1" do
    test "makes the user alone, without a password: the workspace is theirs to make" do
      {:ok, user} = Users.create(%{"email" => "Alice@Example.com", "name" => "A"})

      assert {user.email, user.has_password} == {"alice@example.com", false}
      assert Workspaces.list_for_user(user.id) == []
    end

    test "rejects a duplicate email regardless of case, and reports every field" do
      register!("bob@example.com")

      assert {:error, {:invalid, %{"email" => %{code: :already_exists}}}} =
               Users.create(%{"email" => "BOB@example.com", "name" => "Bob"})

      assert {:error,
              {:invalid, %{"email" => %{code: :invalid_email}, "name" => %{code: :blank}}}} =
               Users.create(%{"email" => "nope", "name" => " "})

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

  describe "signing in with a code" do
    @ip {10, 0, 0, 1}

    defp code!(email) do
      :ok = Users.send_code(%{"email" => email}, @ip)
      assert_received {:mail, :login_code, ^email, code}
      code
    end

    test "a new email gives its name and becomes a user; the code is spent" do
      code = code!("new@example.com")
      sign_in = %{"email" => " New@Example.com", "code" => code}

      # Asked without a name, the code stays good.
      assert {:error, {:invalid, %{"name" => %{code: :required}}}} =
               Users.sign_in_with_code(sign_in)

      assert {:ok, %{user: user, token: token, created: true}} =
               Users.sign_in_with_code(Map.put(sign_in, "name", "Nina"))

      assert {user.email, user.name, user.has_password} == {"new@example.com", "Nina", false}
      assert Users.get_session(token).user.id == user.id

      assert {:error, {:invalid, %{"code" => %{code: :expired}}}} =
               Users.sign_in_with_code(sign_in)
    end

    test "an account signs in, the code sent alike for any email" do
      %{user: user} = register!("bob@example.com")
      code = code!("bob@example.com")

      assert {:ok, %{user: %{id: id}, created: false}} =
               Users.sign_in_with_code(%{"email" => "bob@example.com", "code" => code})

      assert id == user.id
    end

    test "wrong codes count; five spend it, and a new code replaces the old" do
      code = code!("c@example.com")

      sign_in =
        &Users.sign_in_with_code(%{"email" => "c@example.com", "code" => &1, "name" => "C"})

      wrong = if code == "000000", do: "111111", else: "000000"

      for _ <- 1..5,
          do: assert({:error, {:invalid, %{"code" => %{code: :wrong}}}} = sign_in.(wrong))

      assert {:error, {:invalid, %{"code" => %{code: :expired}}}} = sign_in.(code)

      old = code!("c@example.com")
      new = code!("c@example.com")
      if old != new, do: assert({:error, {:invalid, %{"code" => _}}} = sign_in.(old))
      assert {:ok, _} = sign_in.(new)
    end

    test "a code lives ten minutes" do
      code = code!("d@example.com")
      DB.query!("UPDATE login_codes SET expires_at = now() - interval '1 second'")

      assert {:error, {:invalid, %{"code" => %{code: :expired}}}} =
               Users.sign_in_with_code(%{"email" => "d@example.com", "code" => code})
    end

    test "codes are limited per email and per client address" do
      for _ <- 1..5, do: :ok = Users.send_code(%{"email" => "e@example.com"}, @ip)

      assert {:error, {:rate_limited, _}} = Users.send_code(%{"email" => "e@example.com"}, @ip)

      for i <- 1..15, do: Users.send_code(%{"email" => "f#{i}@example.com"}, @ip)

      assert {:error, {:rate_limited, _}} = Users.send_code(%{"email" => "g@example.com"}, @ip)
      assert :ok = Users.send_code(%{"email" => "g@example.com"}, {10, 0, 0, 2})
    end

    test "an email is checked" do
      assert {:error, {:invalid, %{"email" => %{code: :invalid_email}}}} =
               Users.send_code(%{"email" => "nope"}, @ip)
    end
  end

  describe "set_password/3" do
    test "a first password needs only the session; a change needs the current one" do
      {:ok, user} = Users.create(%{"email" => "p@example.com", "name" => "P"})
      assert {:error, :invalid_credentials} = Users.authenticate("p@example.com", "")

      assert {:error, {:invalid, %{"password" => %{code: :invalid_length}}}} =
               Users.set_password(user, nil, %{"password" => "short"})

      assert :ok = Users.set_password(user, nil, %{"password" => "first-password"})
      assert {:ok, user} = Users.authenticate("p@example.com", "first-password")
      assert user.has_password

      assert {:error, {:invalid, %{"current_password" => %{code: :required}}}} =
               Users.set_password(user, nil, %{"password" => "second-password"})

      assert :ok =
               Users.set_password(user, nil, %{
                 "current_password" => "first-password",
                 "password" => "second-password"
               })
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
      assert Users.end_other_sessions(ctx.user, ctx.laptop) == 1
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
