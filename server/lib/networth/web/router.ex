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

  alias Networth.{Currencies, DB, Users, Workspaces}
  alias Networth.Web.Serializer

  plug Plug.RequestId
  plug Plug.Logger
  plug :match
  plug Plug.Parsers, parsers: [:json], pass: ["application/json"], json_decoder: Jason
  plug :fetch_query_params
  plug :authenticate
  plug :dispatch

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

  # Signing in, and up, by a code sent to the email.
  post "/api/login/code" do
    send_empty(conn, Users.send_code(conn.body_params, conn.remote_ip))
  end

  post "/api/login/code/verify" do
    case Users.sign_in_with_code(conn.body_params, device(conn)) do
      {:ok, %{user: user, token: token, created: created}} ->
        {conn, body} = deliver_token(conn, %{user: Serializer.user(user)}, token)
        send_json(conn, if(created, do: 201, else: 200), body)

      error ->
        send_error(conn, error)
    end
  end

  post "/api/login" do
    %{user_agent: user_agent} = device(conn)

    case Users.login(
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

  post "/api/logout" do
    :ok = Users.delete_session(conn.assigns.session_id)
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
      Users.set_password(conn.assigns.current_user, conn.assigns.session_id, conn.body_params)

    send_empty(conn, result)
  end

  get "/api/me/sessions" do
    %{current_user: user, session_id: current} = conn.assigns
    send_list(conn, Users.list_sessions(user, current), :sessions, &Serializer.session/1)
  end

  # Signs out every other device.
  delete "/api/me/sessions" do
    %{current_user: user, session_id: current} = conn.assigns
    Users.end_other_sessions(user, current)
    send_resp(conn, 204, "")
  end

  delete "/api/me/sessions/:id" do
    %{current_user: user, session_id: current} = conn.assigns
    send_empty(conn, Users.end_session(user, id, current))
  end

  get "/api/workspaces" do
    send_list(
      conn,
      Workspaces.list_for_user(conn.assigns.current_user.id),
      :workspaces,
      &Serializer.workspace/1
    )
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
end
