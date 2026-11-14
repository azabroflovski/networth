defmodule Networth.Auth.SessionsTest do
  use Networth.DataCase

  describe "tokens" do
    test "a session's token resolves to the user until the session ends" do
      %{user: user} = register!()
      token = Auth.create_session(user.id, "code", %{user_agent: "Firefox", ip: "10.0.0.1"})

      assert %{id: id, user: %{id: user_id}} = Auth.get_session(token)
      assert user_id == user.id
      assert Auth.get_session("bogus") == nil

      :ok = Auth.delete_session(id)
      assert Auth.get_session(token) == nil
    end

    test "expired sessions are rejected and deleted by the cleanup" do
      %{user: user} = register!()
      expired = Auth.create_session(user.id, "code")
      live = Auth.create_session(user.id, "code")

      DB.query!(
        "UPDATE user_sessions SET expires_at = now() - interval '1 second' WHERE token_hash = $1",
        [:crypto.hash(:sha256, expired)]
      )

      assert Auth.get_session(expired) == nil
      assert Auth.delete_expired_sessions() == 1
      assert Auth.get_session(live)
    end

    test "being seen is recorded at most every few minutes" do
      %{user: user} = register!()
      token = Auth.create_session(user.id, "code")
      DB.query!("UPDATE user_sessions SET last_seen_at = now() - interval '1 hour'")
      %{id: id} = Auth.get_session(token)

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

      phone =
        Auth.create_session(user.id, "code", %{user_agent: "Safari iPhone", ip: "10.0.0.2"})

      laptop = Auth.create_session(user.id, "code", %{user_agent: "Chrome Mac", ip: "10.0.0.3"})
      %{user: user, phone: Auth.get_session(phone).id, laptop: Auth.get_session(laptop).id}
    end

    test "say how they signed in", ctx do
      assert Enum.all?(Auth.list_sessions(ctx.user, ctx.laptop), &(&1.method == "code"))
    end

    test "are listed with the device, the current one first", ctx do
      assert [%{id: first, current: true, user_agent: "Chrome Mac"} | rest] =
               Auth.list_sessions(ctx.user, ctx.laptop)

      assert first == ctx.laptop
      assert Enum.any?(rest, &(&1.id == ctx.phone and &1.ip == "10.0.0.2" and not &1.current))
    end

    test "another device can be signed out, not the current one", ctx do
      assert :ok = Auth.end_session(ctx.user, ctx.phone, ctx.laptop)
      refute Enum.any?(Auth.list_sessions(ctx.user, ctx.laptop), &(&1.id == ctx.phone))

      assert {:error, {:invalid, %{"id" => %{code: :current_session}}}} =
               Auth.end_session(ctx.user, ctx.laptop, ctx.laptop)

      assert {:error, :not_found} = Auth.end_session(ctx.user, ctx.phone, ctx.laptop)
    end

    test "nobody ends someone else's session", ctx do
      %{user: other} = register!()
      assert {:error, :not_found} = Auth.end_session(other, ctx.phone, nil)
      assert Enum.any?(Auth.list_sessions(ctx.user, ctx.laptop), &(&1.id == ctx.phone))
    end

    test "every other device can be signed out at once", ctx do
      assert Auth.end_other_sessions(ctx.user, ctx.laptop) == 1
      assert [%{id: id}] = Auth.list_sessions(ctx.user, ctx.laptop)
      assert id == ctx.laptop
    end
  end
end
