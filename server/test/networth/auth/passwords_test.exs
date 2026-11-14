defmodule Networth.Auth.PasswordsTest do
  use Networth.DataCase

  describe "set_password/3" do
    test "a first password needs only the session; a change needs the current one" do
      {:ok, user} = Users.create(%{"email" => "p@example.com", "name" => "P"})
      assert {:error, :invalid_credentials} = Auth.authenticate("p@example.com", "")

      assert {:error, {:invalid, %{"password" => %{code: :invalid_length}}}} =
               Auth.set_password(user, nil, %{"password" => "short"})

      assert :ok = Auth.set_password(user, nil, %{"password" => "first-password"})
      assert {:ok, user} = Auth.authenticate("p@example.com", "first-password")
      assert user.has_password

      assert {:error, {:invalid, %{"current_password" => %{code: :required}}}} =
               Auth.set_password(user, nil, %{"password" => "second-password"})

      assert :ok =
               Auth.set_password(user, nil, %{
                 "current_password" => "first-password",
                 "password" => "second-password"
               })
    end
  end

  describe "remove_password/2" do
    test "the password stops signing in; other sessions end, this one stays" do
      %{user: user} = register!("rm@example.com")
      here = Auth.create_session(user.id, "password")
      there = Auth.create_session(user.id, "password")
      %{id: here_id} = Auth.get_session(here)

      assert :ok = Auth.remove_password(user, here_id)

      assert {:error, :invalid_credentials} =
               Auth.authenticate("rm@example.com", "correct horse")

      assert Auth.get_session(here)
      refute Auth.get_session(there)
    end
  end

  describe "authenticate/2" do
    test "authenticates with the right password only" do
      register!("carol@example.com")

      assert {:ok, %{email: "carol@example.com"}} =
               Auth.authenticate(" Carol@example.com", "correct horse")

      assert {:error, :invalid_credentials} = Auth.authenticate("carol@example.com", "wrong")

      assert {:error, :invalid_credentials} =
               Auth.authenticate("nobody@example.com", "correct horse")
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
               Auth.login("dave@example.com", "correct horse", @ip)

      assert %{user: %{email: "dave@example.com"}} = Auth.get_session(token)
    end

    test "locks an email after 5 failed attempts, even for the right password" do
      for _ <- 1..5,
          do:
            assert(Auth.login("dave@example.com", "wrong", @ip) == {:error, :invalid_credentials})

      assert {:error, {:rate_limited, retry_after}} =
               Auth.login("Dave@Example.com", "correct horse", @ip)

      assert retry_after > 0

      # Another account is not affected.
      register!("erin@example.com")
      assert {:ok, %{user: _, token: _}} = Auth.login("erin@example.com", "correct horse", @ip)
    end

    test "a successful login resets the failure count" do
      for _ <- 1..4, do: Auth.login("dave@example.com", "wrong", @ip)
      assert {:ok, %{user: _, token: _}} = Auth.login("dave@example.com", "correct horse", @ip)
      for _ <- 1..4, do: Auth.login("dave@example.com", "wrong", @ip)

      assert {:ok, %{user: _, token: _}} = Auth.login("dave@example.com", "correct horse", @ip)
    end

    test "limits all attempts from one address" do
      for i <- 1..20, do: Auth.login("nobody#{i}@example.com", "x", @ip)

      assert {:error, {:rate_limited, _}} = Auth.login("dave@example.com", "correct horse", @ip)

      assert {:ok, %{user: _, token: _}} =
               Auth.login("dave@example.com", "correct horse", {10, 0, 0, 2})
    end
  end
end
