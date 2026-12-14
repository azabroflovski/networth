defmodule Networth.Web.Router do
  @moduledoc """
  JSON API entry point: public routes, the signed-in user's routes, and
  everything inside a workspace forwarded to `Networth.Web.WorkspaceRouter`.

  Handlers only call a domain function and render its result; all rules
  live in the domain modules. Every path except the public ones requires a
  bearer token or the session cookie (`Networth.Web.Auth`).
  """

  use Plug.Router
  use Plug.ErrorHandler

  import Networth.Web.{Auth, Response}

  alias Networth.{Auth, Currencies, DB, Rates, Users, Workspaces}
  alias Networth.Web.Serializer

  plug Plug.RequestId
  plug :real_ip
  plug Plug.Logger
  plug :match
  plug Plug.Parsers, parsers: [:json], pass: ["application/json"], json_decoder: Jason
  plug :fetch_query_params
  plug :authenticate
  plug :dispatch

  # Behind nginx on the same machine every request comes from 127.0.0.1; the
  # caller's address is in X-Real-IP, trusted only from there.
  defp real_ip(%{remote_ip: {127, 0, 0, 1}} = conn, _opts) do
    with [value] <- get_req_header(conn, "x-real-ip"),
         {:ok, ip} <- value |> String.trim() |> String.to_charlist() |> :inet.parse_address() do
      %{conn | remote_ip: ip}
    else
      _ -> conn
    end
  end

  defp real_ip(conn, _opts), do: conn

  # Public

  get "/health" do
    case DB.ping() do
      :ok -> send_json(conn, 200, %{status: "ok"})
      :error -> send_json(conn, 503, %{status: "database_unavailable"})
    end
  end

  get "/api/currencies" do
    send_list(conn, Currencies.list(), :currencies, &Serializer.currency/1)
  end

  # Signing in, and up: by a code sent to the email, or a password if set.
  post "/api/auth/email/code" do
    send_empty(conn, Auth.send_code(conn.body_params, conn.remote_ip))
  end

  post "/api/auth/email/verify" do
    case Auth.sign_in_with_code(conn.body_params, device(conn)) do
      {:ok, %{user: user, token: token, created: created}} ->
        {conn, body} = deliver_token(conn, %{user: Serializer.user(user)}, token)
        send_json(conn, if(created, do: 201, else: 200), body)

      error ->
        send_error(conn, error)
    end
  end

  post "/api/auth/password" do
    %{user_agent: user_agent} = device(conn)

    case Auth.login(
           conn.body_params["email"],
           conn.body_params["password"],
           conn.remote_ip,
           user_agent
         ) do
      {:ok, %{user: user, token: token}} ->
        {conn, body} = deliver_token(conn, %{user: Serializer.user(user)}, token)
        send_json(conn, 200, body)

      error ->
        send_error(conn, error)
    end
  end

  # The signed-in user

  # Through a provider (Google, …): leaving for it, coming back.
  get "/api/auth/providers" do
    send_list(conn, Auth.providers(), :providers, &Serializer.provider/1)
  end

  get "/api/auth/:provider" do
    leave_for(conn, provider,
      return_to: conn.query_params["return_to"],
      language: conn.query_params["language"]
    )
  end

  match "/api/auth/:provider/callback", via: [:get, :post] do
    {conn, browser_state} = take_oauth_state(conn)
    params = Map.merge(conn.query_params, conn.body_params)

    opts = [
      browser_state: browser_state,
      redirect_uri: callback_url(provider),
      device: device(conn)
    ]

    case Auth.finish_provider(provider, params, opts) do
      {:ok, %{token: nil, return_to: return_to}} ->
        redirect(conn, return_to || "/")

      {:ok, %{token: token, return_to: return_to}} ->
        conn |> put_session_cookie(token) |> redirect(return_to || "/")

      # Linking from the profile goes back there; signing in, to its page.
      {:error, reason, return_to} ->
        redirect(conn, with_param(return_to || "/login", "auth_error", Atom.to_string(reason)))
    end
  end

  post "/api/auth/logout" do
    :ok = Auth.delete_session(conn.assigns.session_id)
    conn |> end_session() |> send_resp(204, "")
  end

  get "/api/me" do
    user = conn.assigns.current_user

    send_json(conn, 200, %{
      user: Serializer.user(user),
      workspaces: Enum.map(Workspaces.list_for_user(user.id), &Serializer.workspace/1)
    })
  end

  patch "/api/me" do
    result = Users.update_profile(conn.assigns.current_user, conn.body_params)
    send_result(conn, result, :user, &Serializer.user/1)
  end

  post "/api/me/password" do
    result =
      Auth.set_password(conn.assigns.current_user, conn.assigns.session_id, conn.body_params)

    send_empty(conn, result)
  end

  delete "/api/me/password" do
    send_empty(conn, Auth.remove_password(conn.assigns.current_user, conn.assigns.session_id))
  end

  get "/api/me/identities" do
    identities = Auth.list_identities(conn.assigns.current_user)
    send_list(conn, identities, :identities, &Serializer.identity/1)
  end

  # Linking a provider: like signing in, as the person signed in.
  get "/api/me/identities/:provider/link" do
    leave_for(conn, provider,
      return_to: conn.query_params["return_to"],
      user: conn.assigns.current_user
    )
  end

  delete "/api/me/identities/:id" do
    send_empty(conn, Auth.unlink_identity(conn.assigns.current_user, id))
  end

  get "/api/me/sessions" do
    %{current_user: user, session_id: current} = conn.assigns
    send_list(conn, Auth.list_sessions(user, current), :sessions, &Serializer.session/1)
  end

  # Signs out every other device.
  delete "/api/me/sessions" do
    %{current_user: user, session_id: current} = conn.assigns
    Auth.end_other_sessions(user, current)
    send_resp(conn, 204, "")
  end

  delete "/api/me/sessions/:id" do
    %{current_user: user, session_id: current} = conn.assigns
    send_empty(conn, Auth.end_session(user, id, current))
  end

  post "/api/workspaces" do
    result = Workspaces.create(conn.assigns.current_user.id, conn.body_params)
    send_result(conn, result, :workspace, &Serializer.workspace/1, 201)
  end

  get "/api/invitations" do
    invitations = Workspaces.pending_invitations(conn.assigns.current_user)
    send_list(conn, invitations, :invitations, &Serializer.invitation/1)
  end

  post "/api/invitations/:id/accept" do
    result = Workspaces.accept_invitation(conn.assigns.current_user, id)
    send_result(conn, result, :workspace, &Serializer.workspace/1)
  end

  post "/api/invitations/:id/decline" do
    send_empty(conn, Workspaces.decline_invitation(conn.assigns.current_user, id))
  end

  # The sources' exchange rates, the same for everyone, to look at.
  get "/api/rates/sources" do
    send_list(conn, Rates.sources(), :sources, &Serializer.rate_source/1)
  end

  get "/api/rates/sources/:source" do
    send_result(conn, Rates.source_rates(source), :source, &Serializer.source_rates/1)
  end

  forward "/api/workspaces/:wid", to: Networth.Web.WorkspaceRouter

  match _ do
    send_json(conn, 404, %{error: "not_found"})
  end

  @impl Plug.ErrorHandler
  def handle_errors(conn, %{reason: reason}) do
    {status, error} =
      case reason do
        %Plug.Parsers.ParseError{} -> {400, "malformed_json"}
        %Plug.Parsers.UnsupportedMediaTypeError{} -> {415, "unsupported_media_type"}
        _ -> {conn.status, "internal_error"}
      end

    send_json(conn, status, %{error: error})
  end

  # Off to the provider, with the state kept by this browser.
  defp leave_for(conn, provider, opts) do
    case Auth.start_provider(provider, Keyword.put(opts, :redirect_uri, callback_url(provider))) do
      {:ok, %{url: url, state: state}} -> conn |> put_oauth_state(state) |> redirect(url)
      error -> send_error(conn, error)
    end
  end

  # Where the provider sends the person back: the app's own address.
  defp callback_url(provider),
    do: Application.fetch_env!(:networth, :public_url) <> "/api/auth/#{provider}/callback"

  defp redirect(conn, "/" <> _ = path),
    do: redirect(conn, Application.fetch_env!(:networth, :public_url) <> path)

  defp redirect(conn, url), do: conn |> put_resp_header("location", url) |> send_resp(302, "")

  defp with_param(path, key, value) do
    separator = if String.contains?(path, "?"), do: "&", else: "?"
    path <> separator <> URI.encode_query([{key, value}])
  end
end
