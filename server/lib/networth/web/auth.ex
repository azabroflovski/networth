defmodule Networth.Web.Auth do
  @moduledoc """
  Authentication plugs.

  `authenticate/2` resolves the user and their session from the bearer token
  or the session cookie for every path except the public ones, so a new route is protected
  unless it is listed here. `authorize_workspace/2` turns membership in the
  workspace of the path into `conn.assigns.scope`; non-members get 404.

  The browser signs in with `"session": "cookie"`: the token goes into an
  HttpOnly cookie instead of the response body (DECISIONS «Workspaces и доступ»). A request
  that changes data on a cookie must carry an `Origin` of the same host (the
  port may differ behind a proxy).
  """

  import Plug.Conn
  import Networth.Web.Response, only: [send_error: 2]

  alias Networth.{Auth, Workspaces}

  @public [
    "/health",
    "/api/auth/email/code",
    "/api/auth/email/verify",
    "/api/auth/password",
    "/api/currencies"
  ]
  @cookie "networth_session"
  @safe_methods ["GET", "HEAD", "OPTIONS"]

  def authenticate(%{request_path: path} = conn, _opts) when path in @public, do: conn

  # Leaving for a provider and coming back are before signing in.
  def authenticate(%{request_path: "/api/auth/" <> rest} = conn, _opts) when rest != "logout",
    do: conn

  def authenticate(conn, _opts) do
    conn = fetch_cookies(conn)

    with {source, token} <- token(conn),
         %{id: session_id, user: user} <- Auth.get_session(token),
         :ok <- check_origin(conn, source) do
      conn |> assign(:current_user, user) |> assign(:session_id, session_id)
    else
      {:error, _} = error -> conn |> send_error(error) |> halt()
      _ -> conn |> send_error({:error, :unauthorized}) |> halt()
    end
  end

  @doc "What is known of the client device, kept with a new session."
  def device(conn) do
    %{
      user_agent: conn |> get_req_header("user-agent") |> List.first(),
      ip: conn.remote_ip |> :inet.ntoa() |> to_string()
    }
  end

  @doc """
  Hands a new token to the client: as the session cookie when the request
  asked for `"session": "cookie"`, otherwise in the response body.
  """
  def deliver_token(conn, body, token) do
    if conn.body_params["session"] == "cookie" do
      {put_resp_cookie(conn, @cookie, token, cookie_options()), body}
    else
      {conn, Map.put(body, :token, token)}
    end
  end

  def end_session(conn), do: delete_resp_cookie(conn, @cookie, cookie_options())

  @doc "Starts the browser session: the token in its cookie."
  def put_session_cookie(conn, token), do: put_resp_cookie(conn, @cookie, token, cookie_options())

  # The state of a sign-in through a provider, kept by the browser that began
  # it. Lax, not Strict: it must come back with the navigation from the
  # provider's site.
  @oauth_cookie "networth_oauth"

  def put_oauth_state(conn, state),
    do: put_resp_cookie(conn, @oauth_cookie, state, oauth_cookie_options())

  @doc "The kept state, and the response without it."
  def take_oauth_state(conn) do
    conn = fetch_cookies(conn)

    {delete_resp_cookie(conn, @oauth_cookie, oauth_cookie_options()),
     conn.req_cookies[@oauth_cookie]}
  end

  defp oauth_cookie_options do
    [
      http_only: true,
      same_site: "Lax",
      secure: Application.get_env(:networth, :secure_cookies, false),
      path: "/api/",
      max_age: 600
    ]
  end

  defp cookie_options do
    [
      http_only: true,
      same_site: "Strict",
      secure: Application.get_env(:networth, :secure_cookies, false),
      path: "/",
      max_age: Application.fetch_env!(:networth, :token_ttl_days) * 86_400
    ]
  end

  defp token(conn) do
    case {bearer_token(conn), conn.req_cookies[@cookie]} do
      {token, _} when is_binary(token) -> {:bearer, token}
      {nil, token} when is_binary(token) -> {:cookie, token}
      _ -> nil
    end
  end

  defp check_origin(%{method: method}, source) when source == :bearer or method in @safe_methods,
    do: :ok

  defp check_origin(conn, :cookie) do
    with [origin] <- get_req_header(conn, "origin"),
         %URI{host: host} <- URI.parse(origin),
         true <- host == conn.host do
      :ok
    else
      _ -> {:error, :forbidden}
    end
  end

  def authorize_workspace(conn, _opts) do
    case Workspaces.authorize(conn.assigns.current_user.id, conn.path_params["wid"]) do
      {:ok, scope} -> assign(conn, :scope, scope)
      error -> conn |> send_error(error) |> halt()
    end
  end

  defp bearer_token(conn) do
    case get_req_header(conn, "authorization") do
      ["Bearer " <> token] -> token
      _ -> nil
    end
  end
end
