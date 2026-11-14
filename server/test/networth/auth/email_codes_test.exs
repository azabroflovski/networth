defmodule Networth.Auth.EmailCodesTest do
  use Networth.DataCase

  describe "signing in with a code" do
    @ip {10, 0, 0, 1}

    defp code!(email) do
      :ok = Auth.send_code(%{"email" => email}, @ip)
      assert_received {:mail, :login_code, ^email, code}
      code
    end

    test "a new email gives its name and becomes a user; the code is spent" do
      code = code!("new@example.com")
      sign_in = %{"email" => " New@Example.com", "code" => code}

      # Asked without a name, the code stays good.
      assert {:error, {:invalid, %{"name" => %{code: :required}}}} =
               Auth.sign_in_with_code(sign_in)

      assert {:ok, %{user: user, token: token, created: true}} =
               Auth.sign_in_with_code(Map.put(sign_in, "name", "Nina"))

      assert {user.email, user.name, user.has_password} == {"new@example.com", "Nina", false}
      assert Auth.get_session(token).user.id == user.id

      assert {:error, {:invalid, %{"code" => %{code: :expired}}}} =
               Auth.sign_in_with_code(sign_in)
    end

    test "an account signs in, the code sent alike for any email" do
      %{user: user} = register!("bob@example.com")
      code = code!("bob@example.com")

      assert {:ok, %{user: %{id: id}, created: false}} =
               Auth.sign_in_with_code(%{"email" => "bob@example.com", "code" => code})

      assert id == user.id
    end

    test "wrong codes count; five spend it, and a new code replaces the old" do
      code = code!("c@example.com")

      sign_in =
        &Auth.sign_in_with_code(%{"email" => "c@example.com", "code" => &1, "name" => "C"})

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
      DB.query!("UPDATE email_codes SET expires_at = now() - interval '1 second'")

      assert {:error, {:invalid, %{"code" => %{code: :expired}}}} =
               Auth.sign_in_with_code(%{"email" => "d@example.com", "code" => code})
    end

    test "codes are limited per email and per client address" do
      for _ <- 1..5, do: :ok = Auth.send_code(%{"email" => "e@example.com"}, @ip)

      assert {:error, {:rate_limited, _}} = Auth.send_code(%{"email" => "e@example.com"}, @ip)

      for i <- 1..15, do: Auth.send_code(%{"email" => "f#{i}@example.com"}, @ip)

      assert {:error, {:rate_limited, _}} = Auth.send_code(%{"email" => "g@example.com"}, @ip)
      assert :ok = Auth.send_code(%{"email" => "g@example.com"}, {10, 0, 0, 2})
    end

    test "an email is checked" do
      assert {:error, {:invalid, %{"email" => %{code: :invalid_email}}}} =
               Auth.send_code(%{"email" => "nope"}, @ip)
    end
  end
end
