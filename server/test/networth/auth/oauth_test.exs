defmodule Networth.Auth.OAuthTest do
  use Networth.DataCase

  alias Networth.FakeProvider

  @redirect "http://localhost:5173/api/auth/google/callback"

  setup do
    FakeProvider.start()
    :ok
  end

  # Leaves for Google; returns the browser's state and the request's nonce.
  defp leave(opts \\ []) do
    {:ok, %{url: url, state: state}} =
      Auth.start_provider("google", Keyword.put(opts, :redirect_uri, @redirect))

    query = url |> URI.parse() |> Map.fetch!(:query) |> URI.decode_query()
    assert query["state"] == state
    assert query["code_challenge_method"] == "S256"
    {state, query["nonce"]}
  end

  defp back(state, browser_state \\ :same, params \\ %{}) do
    params = Map.merge(%{"state" => state, "code" => "code"}, params)
    browser = if browser_state == :same, do: state, else: browser_state
    Auth.finish_provider("google", params, browser_state: browser, redirect_uri: @redirect)
  end

  @claims %{"sub" => "g-1", "email" => "aza@test.com", "email_verified" => true, "name" => "Аза"}

  test "a new person signs up through Google, with a session, in the screen's language" do
    {state, nonce} = leave(return_to: "/report", language: "ru")
    FakeProvider.serve(@claims, nonce)

    assert {:ok, %{user: user, created: true, token: token, return_to: "/report"}} = back(state)
    assert {user.email, user.language} == {"aza@test.com", "ru"}
    assert %{user: %{id: id}} = Auth.get_session(token)
    assert id == user.id
    assert [%{method: "google"}] = Auth.list_sessions(user, nil)
  end

  test "an account of the same email is linked, and the next time found by subject" do
    %{user: me} = register!("aza@test.com")
    {state, nonce} = leave()
    FakeProvider.serve(@claims, nonce)
    assert {:ok, %{user: %{id: id}, created: false}} = back(state)
    assert id == me.id

    {state, nonce} = leave()
    FakeProvider.serve(%{@claims | "email" => "changed@test.com"}, nonce)
    assert {:ok, %{user: %{id: ^id}}} = back(state)
  end

  test "linking from the profile makes no session" do
    %{user: me} = register!("me@test.com")
    {state, nonce} = leave(user: me, return_to: "/?settings=profile")
    FakeProvider.serve(@claims, nonce)

    assert {:ok, %{user: %{id: id}, token: nil, return_to: "/?settings=profile"}} = back(state)
    assert id == me.id
    assert [%{provider: "google"}] = Auth.list_identities(me)
  end

  test "the attempt is bound to the browser and spent on return" do
    {state, nonce} = leave()
    FakeProvider.serve(@claims, nonce)

    assert {:error, :invalid_state, nil} = back(state, "another browser")
    assert {:error, :invalid_state, nil} = back(state, nil)
    assert {:ok, _} = back(state)
    assert {:error, :invalid_state, nil} = back(state)
  end

  test "an old attempt is not taken" do
    {state, nonce} = leave()
    FakeProvider.serve(@claims, nonce)
    DB.query!("UPDATE oauth_requests SET expires_at = now() - interval '1 second'")
    assert {:error, :invalid_state, nil} = back(state)
  end

  test "a token for another app, or another sign-in, is refused" do
    {state, nonce} = leave()
    FakeProvider.serve(Map.put(@claims, "aud", "someone-else"), nonce)
    assert {:error, :provider_failed, nil} = back(state)

    {state, _nonce} = leave()
    FakeProvider.serve(@claims, "another-nonce")
    assert {:error, :provider_failed, nil} = back(state)
    assert %{n: 0} = DB.one("SELECT count(*) AS n FROM users")
  end

  test "cancelling at Google is said so" do
    {state, _} = leave(return_to: "/")
    assert {:error, :cancelled, "/"} = back(state, :same, %{"error" => "access_denied"})
  end

  test "an unverified email at Google is proved by a code first" do
    register!("aza@test.com")
    {state, nonce} = leave()
    FakeProvider.serve(%{@claims | "email_verified" => false}, nonce)
    assert {:error, :email_unconfirmed, nil} = back(state)
  end

  test "return_to stays within the app" do
    for outside <- ["https://evil.example", "//evil.example", "/\\evil.example", "report"] do
      {state, _} = leave(return_to: outside)
      assert %{return_to: nil} = DB.one("SELECT return_to FROM oauth_requests")
      DB.query!("DELETE FROM oauth_requests")
      _ = state
    end
  end

  test "GitHub gives its primary email, and says whether it is verified" do
    github = fn emails ->
      {:ok, %{url: url, state: state}} =
        Auth.start_provider("github", redirect_uri: @redirect)

      assert url =~ "https://github.com/login/oauth/authorize"
      FakeProvider.serve_github(%{"id" => 42, "login" => "aza", "name" => nil}, emails)

      Auth.finish_provider("github", %{"state" => state, "code" => "c"},
        browser_state: state,
        redirect_uri: @redirect
      )
    end

    other = %{"email" => "old@test.com", "primary" => false, "verified" => true}
    primary = %{"email" => "aza@test.com", "primary" => true, "verified" => false}
    assert {:error, :email_unconfirmed, nil} = github.([other, primary])

    assert {:ok, %{user: user, created: true}} =
             github.([other, %{primary | "verified" => true}])

    assert {user.email, user.name} == {"aza@test.com", "aza"}
    assert [%{provider: "github"}] = Auth.list_identities(user)
  end

  test "a language the app does not speak is refused before leaving" do
    assert {:error, {:invalid, %{"language" => %{code: :invalid_choice}}}} =
             Auth.start_provider("google", redirect_uri: @redirect, language: "de")
  end

  test "a provider without keys is not there" do
    keys = Application.get_env(:networth, :providers)
    on_exit(fn -> Application.put_env(:networth, :providers, keys) end)
    Application.put_env(:networth, :providers, Keyword.delete(keys, :github))

    assert {:error, :not_found} = Auth.start_provider("github", redirect_uri: @redirect)
    assert {:error, :not_found} = Auth.start_provider("nope", redirect_uri: @redirect)
    assert Auth.providers() == [%{key: "google"}]
  end
end
