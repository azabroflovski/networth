defmodule Networth.ConnCase do
  @moduledoc """
  HTTP tests: the database is reset like in `Networth.DataCase`, and
  requests go through `Networth.Web.Router`.
  """

  use ExUnit.CaseTemplate

  import Plug.Conn
  import Plug.Test
  import ExUnit.Assertions

  alias Networth.Web.Router

  using do
    quote do
      import Plug.Conn
      import Plug.Test
      import Networth.{ConnCase, DataCase}

      alias Networth.{Accounts, Auth, Categories, DB, Ledger, Scope, Tags, Users, Workspaces}
      alias Networth.Web.Router
    end
  end

  setup do
    Networth.DataCase.reset_database()
    :ok
  end

  @doc "Sends a request; returns `{status, decoded body or nil}`."
  def request(method, path, body \\ nil, token \\ nil) do
    conn = method |> build(path, body, token) |> call()
    {conn.status, if(conn.resp_body == "", do: nil, else: Jason.decode!(conn.resp_body))}
  end

  @doc "A request conn with an optional JSON body and bearer token."
  def build(method, path, body \\ nil, token \\ nil) do
    conn =
      if body,
        do:
          conn(method, path, Jason.encode!(body))
          |> put_req_header("content-type", "application/json"),
        else: conn(method, path)

    if token, do: put_req_header(conn, "authorization", "Bearer " <> token), else: conn
  end

  def call(conn), do: Router.call(conn, Router.init([]))

  @doc """
  Signs up over HTTP with a code, sets the password "password123" and makes
  a workspace; returns `{token, workspace_id}`.
  """
  def register(email) do
    {204, nil} = request(:post, "/api/auth/email/code", %{email: email})
    assert_received {:mail, :login_code, ^email, code}

    {201, %{"token" => token}} =
      request(:post, "/api/auth/email/verify", %{email: email, code: code, name: "U"})

    {204, nil} = request(:post, "/api/me/password", %{password: "password123"}, token)

    {201, %{"workspace" => %{"id" => id}}} =
      request(:post, "/api/workspaces", %{name: "Personal", language: "en"}, token)

    {token, id}
  end
end
