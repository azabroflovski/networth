defmodule Networth.Web.AuthTest do
  @moduledoc "Signing up and in, tokens, public paths and request ids."
  use Networth.ConnCase

  test "authentication is required and tokens can be revoked" do
    {token, ws} = register("auth@example.com")

    assert {401, _} = request(:get, "/api/me")
    assert {401, _} = request(:get, "/api/workspaces/#{ws}/accounts", nil, "bogus")

    assert {200, %{"user" => %{"email" => "auth@example.com"}, "workspaces" => [_]}} =
             request(:get, "/api/me", nil, token)

    assert {200, %{"token" => token2}} =
             request(:post, "/api/auth/password", %{
               email: "auth@example.com",
               password: "password123"
             })

    assert {401, %{"error" => "invalid_credentials"}} =
             request(:post, "/api/auth/password", %{email: "auth@example.com", password: "nope"})

    for _ <- 1..4,
        do: request(:post, "/api/auth/password", %{email: "auth@example.com", password: "nope"})

    conn =
      conn(
        :post,
        "/api/auth/password",
        Jason.encode!(%{email: "auth@example.com", password: "password123"})
      )
      |> put_req_header("content-type", "application/json")
      |> Router.call(Router.init([]))

    assert conn.status == 429
    assert Jason.decode!(conn.resp_body) == %{"error" => "rate_limited"}
    assert [retry_after] = get_resp_header(conn, "retry-after")
    assert String.to_integer(retry_after) > 0

    assert {204, nil} = request(:post, "/api/auth/logout", nil, token)
    assert {401, _} = request(:get, "/api/me", nil, token)
    assert {200, _} = request(:get, "/api/me", nil, token2)
  end

  test "the browser session lives in an HttpOnly cookie; changes need the same origin" do
    {204, nil} = request(:post, "/api/auth/email/code", %{email: "cookie@example.com"})
    assert_received {:mail, :login_code, "cookie@example.com", code}

    signup = %{
      email: "cookie@example.com",
      code: code,
      name: "U",
      language: "ru",
      session: "cookie"
    }

    conn = build(:post, "/api/auth/email/verify", signup) |> call()

    assert conn.status == 201
    refute Map.has_key?(Jason.decode!(conn.resp_body), "token")
    assert [cookie] = get_resp_header(conn, "set-cookie")
    assert cookie =~ "networth_session="
    assert cookie =~ ~r/HttpOnly/i
    assert cookie =~ ~r/SameSite=Strict/i
    token = conn.resp_cookies["networth_session"].value

    with_cookie = fn conn -> put_req_cookie(conn, "networth_session", token) end

    me = build(:get, "/api/me") |> with_cookie.() |> call()
    assert %{"user" => %{"language" => "ru"}} = Jason.decode!(me.resp_body)

    create = fn origin ->
      conn =
        build(:post, "/api/workspaces", %{name: "Shared"})
        |> with_cookie.()
        |> Map.put(:host, "app.test")

      conn = if origin, do: put_req_header(conn, "origin", origin), else: conn
      call(conn).status
    end

    assert create.(nil) == 403
    assert create.("https://evil.test") == 403
    assert create.("http://app.test") == 201

    assert {201, _} = request(:post, "/api/workspaces", %{name: "Bearer"}, token)

    logout =
      build(:post, "/api/auth/logout")
      |> with_cookie.()
      |> Map.put(:host, "app.test")
      |> put_req_header("origin", "http://app.test")
      |> call()

    assert logout.status == 204
    assert logout.resp_cookies["networth_session"].max_age == 0
    assert (build(:get, "/api/me") |> with_cookie.() |> call()).status == 401

    {204, nil} = request(:post, "/api/auth/email/code", %{email: "cookie@example.com"})
    assert_received {:mail, :login_code, "cookie@example.com", again}

    login =
      build(:post, "/api/auth/email/verify", %{
        email: "cookie@example.com",
        code: again,
        session: "cookie"
      })
      |> call()

    assert login.status == 200
    refute Map.has_key?(Jason.decode!(login.resp_body), "token")
    assert login.resp_cookies["networth_session"].value
  end

  test "profile: name and password; a new password ends other sessions" do
    {token, _ws} = register("profile@example.com")

    {200, %{"token" => other}} =
      request(:post, "/api/auth/password", %{
        email: "profile@example.com",
        password: "password123"
      })

    assert {200, %{"user" => %{"name" => "Анна"}}} =
             request(:patch, "/api/me", %{name: "  Анна "}, token)

    assert {200, %{"user" => %{"name" => "Анна", "language" => "ru"}}} =
             request(:patch, "/api/me", %{language: "ru"}, token)

    assert {422, %{"errors" => %{"name" => %{"code" => "blank"}, "language" => %{}}}} =
             request(:patch, "/api/me", %{name: " ", language: "ru-RU"}, token)

    assert {200, %{"user" => %{"settings" => %{"money_format" => "compact"}}}} =
             request(:get, "/api/me", nil, token)

    assert {200, %{"user" => %{"settings" => %{"money_format" => "full"}, "language" => "ru"}}} =
             request(:patch, "/api/me", %{settings: %{money_format: "full"}}, token)

    assert {200, %{"user" => %{"settings" => %{"money_format" => "full"}}}} =
             request(:patch, "/api/me", %{settings: %{}}, token)

    assert {422,
            %{"errors" => %{"settings.money_format" => %{"code" => "invalid_choice"}} = errors}} =
             request(:patch, "/api/me", %{settings: %{money_format: "big", theme: "x"}}, token)

    assert %{"settings.theme" => %{"code" => "unknown_setting"}} = errors

    assert {422, %{"errors" => %{"settings" => %{"code" => "not_object"}}}} =
             request(:patch, "/api/me", %{settings: "full"}, token)

    password = "/api/me/password"

    assert {422, %{"errors" => %{"current_password" => %{"code" => "wrong_password"}}}} =
             request(
               :post,
               password,
               %{current_password: "nope", password: "new-password"},
               token
             )

    assert {422, %{"errors" => %{"password" => %{"code" => "invalid_length"}}}} =
             request(
               :post,
               password,
               %{current_password: "password123", password: "short"},
               token
             )

    assert {204, nil} =
             request(
               :post,
               password,
               %{current_password: "password123", password: "new-password"},
               token
             )

    assert {200, _} = request(:get, "/api/me", nil, token)
    assert {401, _} = request(:get, "/api/me", nil, other)

    assert {200, _} =
             request(:post, "/api/auth/password", %{
               email: "profile@example.com",
               password: "new-password"
             })
  end

  test "sessions: the devices are listed and can be signed out" do
    {_, _} = register("devices@example.com")
    login = %{email: "devices@example.com", password: "password123"}

    phone =
      Plug.Test.conn(:post, "/api/auth/password", Jason.encode!(login))
      |> Plug.Conn.put_req_header("content-type", "application/json")
      |> Plug.Conn.put_req_header("user-agent", "Mozilla/5.0 (iPhone) Safari")
      |> Plug.Conn.put_req_header("x-real-ip", "203.0.113.7")
      |> call()
      |> then(&Jason.decode!(&1.resp_body)["token"])

    {200, %{"token" => laptop}} = request(:post, "/api/auth/password", login)

    {200, %{"sessions" => [current | others]}} = request(:get, "/api/me/sessions", nil, laptop)
    assert current["current"]
    phone_session = Enum.find(others, &(&1["user_agent"] == "Mozilla/5.0 (iPhone) Safari"))
    # Behind nginx on the same machine: the caller's address from X-Real-IP.
    assert phone_session["ip"] == "203.0.113.7"

    assert {422, %{"errors" => %{"id" => %{"code" => "current_session"}}}} =
             request(:delete, "/api/me/sessions/#{current["id"]}", nil, laptop)

    assert {204, nil} = request(:delete, "/api/me/sessions/#{phone_session["id"]}", nil, laptop)
    assert {401, _} = request(:get, "/api/me", nil, phone)

    assert {204, nil} = request(:delete, "/api/me/sessions", nil, laptop)
    assert {200, %{"sessions" => [_only]}} = request(:get, "/api/me/sessions", nil, laptop)
  end

  test "every path requires a token except the public ones" do
    {token, ws} = register("paths@example.com")

    for path <- ["/api/me", "/api/invitations", "/api/nope", "/api/workspaces/#{ws}/accounts"] do
      assert {401, %{"error" => "unauthorized"}} = request(:get, path), path
    end

    assert {200, _} = request(:get, "/api/currencies")
    assert {200, _} = request(:get, "/health")

    assert {401, _} =
             request(:post, "/api/auth/password", %{email: "paths@example.com", password: "nope"})

    assert {404, %{"error" => "not_found"}} =
             request(:get, "/api/workspaces/#{ws}/nope", nil, token)

    assert {404, %{"error" => "not_found"}} =
             request(:get, "/api/workspaces/not-a-uuid/accounts", nil, token)
  end

  test "health check" do
    assert {200, %{"status" => "ok"}} = request(:get, "/health")
  end

  test "every response carries a request id" do
    conn = Router.call(conn(:get, "/health"), Router.init([]))
    assert [id] = get_resp_header(conn, "x-request-id")
    assert byte_size(id) > 0
  end

  describe "through a provider" do
    setup do
      Networth.FakeProvider.start()
      :ok
    end

    test "leaving keeps the state in the browser; coming back starts the session" do
      leave = build(:get, "/api/auth/google?return_to=/report") |> call()
      assert leave.status == 302
      [location] = get_resp_header(leave, "location")
      assert location =~ "https://accounts.google.com/"
      query = location |> URI.parse() |> Map.fetch!(:query) |> URI.decode_query()
      state = leave.resp_cookies["networth_oauth"].value
      assert state == query["state"]
      assert get_resp_header(leave, "set-cookie") |> Enum.any?(&(&1 =~ ~r/SameSite=Lax/i))

      claims = %{"sub" => "g-1", "email" => "web@test.com", "email_verified" => true}
      Networth.FakeProvider.serve(claims, query["nonce"])

      back =
        build(:get, "/api/auth/google/callback?state=#{state}&code=c")
        |> put_req_cookie("networth_oauth", state)
        |> call()

      assert back.status == 302
      assert get_resp_header(back, "location") == ["http://localhost:5173/report"]
      token = back.resp_cookies["networth_session"].value
      me = build(:get, "/api/me") |> put_req_cookie("networth_session", token) |> call()
      assert %{"user" => %{"email" => "web@test.com"}} = Jason.decode!(me.resp_body)
    end

    test "a return without this browser's state goes to the sign-in page with the reason" do
      leave = build(:get, "/api/auth/google") |> call()
      state = leave.resp_cookies["networth_oauth"].value
      back = build(:get, "/api/auth/google/callback?state=#{state}&code=c") |> call()

      assert get_resp_header(back, "location") ==
               ["http://localhost:5173/login?auth_error=invalid_state"]

      refute back.resp_cookies["networth_session"]
    end

    test "only the providers that are on are listed" do
      assert {200, %{"providers" => [%{"key" => "google"}, %{"key" => "github"}]}} =
               request(:get, "/api/auth/providers")

      assert {404, _} = request(:get, "/api/auth/telegram")
    end
  end
end
