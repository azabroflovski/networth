defmodule Networth.Web.WorkspaceRouter do
  @moduledoc """
  Routes inside one workspace, `/api/workspaces/:wid/...`. The request is
  made on behalf of a member: `authorize_workspace` puts the scope in
  `conn.assigns` before any route runs.
  """

  use Plug.Router

  import Networth.Web.{Auth, Response}

  alias Networth.{
    Accounts,
    Activity,
    Budgets,
    Categories,
    Jobs,
    Ledger,
    People,
    Rates,
    Recurring,
    Reports,
    Tags,
    Workspaces
  }

  alias Networth.Web.Serializer

  plug :authorize_workspace
  plug :match
  plug :dispatch

  # Workspace, members, invitations, activity

  get "/" do
    send_json(conn, 200, %{workspace: Serializer.workspace(Workspaces.get(scope(conn)))})
  end

  patch "/" do
    send_result(
      conn,
      Workspaces.update(scope(conn), conn.body_params),
      :workspace,
      &Serializer.workspace/1
    )
  end

  delete "/" do
    result = Workspaces.schedule_deletion(scope(conn), conn.body_params)
    send_result(conn, result, :workspace, &Serializer.workspace/1, 202)
  end

  post "/restore" do
    send_result(
      conn,
      Workspaces.cancel_deletion(scope(conn)),
      :workspace,
      &Serializer.workspace/1
    )
  end

  get "/members" do
    send_list(conn, Workspaces.list_members(scope(conn)), :members, &Serializer.member/1)
  end

  patch "/members/:user_id" do
    result = Workspaces.update_member(scope(conn), user_id, conn.body_params)
    send_result(conn, result, :member, &Serializer.member/1)
  end

  delete "/members/:user_id" do
    send_empty(conn, Workspaces.remove_member(scope(conn), user_id))
  end

  get "/invitations" do
    send_list(
      conn,
      Workspaces.list_invitations(scope(conn)),
      :invitations,
      &Serializer.invitation/1
    )
  end

  post "/invitations" do
    result = Workspaces.invite(scope(conn), conn.body_params)
    send_result(conn, result, :invitation, &Serializer.invitation/1, 201)
  end

  delete "/invitations/:id" do
    send_empty(conn, Workspaces.revoke_invitation(scope(conn), id))
  end

  # The workspace's currencies: its base one and its rates against it; its
  # own rate of a pair, as typed (one currency in quote), set from today or
  # dropped from today.

  get "/rates" do
    send_result(conn, Rates.overview(scope(conn)), :rates, &Serializer.rates/1)
  end

  post "/rates/estimates" do
    send_list(
      conn,
      Rates.estimate(scope(conn), conn.body_params),
      :estimates,
      &Serializer.total/1
    )
  end

  put "/rates/:currency/:against" do
    params = Map.merge(conn.body_params, %{"currency" => currency, "quote" => against})

    result =
      with :ok <- Rates.set_custom(scope(conn), params), do: Rates.overview(scope(conn))

    send_result(conn, result, :rates, &Serializer.rates/1)
  end

  delete "/rates/:currency/:against" do
    :ok = Rates.clear_custom(scope(conn), currency, against)
    send_result(conn, Rates.overview(scope(conn)), :rates, &Serializer.rates/1)
  end

  # What the app does by itself for the workspace, and asking for it now.

  get "/jobs" do
    send_list(conn, Jobs.overview(scope(conn)), :jobs, &Serializer.job_status/1)
  end

  post "/jobs/:kind/run" do
    send_result(conn, Jobs.request(scope(conn), kind), :job, &Serializer.job_status/1)
  end

  get "/activity" do
    send_page(
      conn,
      Activity.list(scope(conn), conn.query_params),
      :events,
      &Serializer.activity_event/1
    )
  end

  # Accounts

  # People

  get "/people" do
    send_list(conn, People.list(scope(conn)), :people, &Serializer.person/1)
  end

  post "/people" do
    result = People.create(scope(conn), conn.body_params)
    send_result(conn, result, :person, &Serializer.person/1, 201)
  end

  patch "/people/:id" do
    result = People.update(scope(conn), id, conn.body_params)
    send_result(conn, result, :person, &Serializer.person/1)
  end

  get "/accounts" do
    send_list(conn, Accounts.list(scope(conn)), :accounts, &Serializer.account/1)
  end

  post "/accounts" do
    send_result(
      conn,
      Accounts.create(scope(conn), conn.body_params),
      :account,
      &Serializer.account/1,
      201
    )
  end

  get "/accounts/:id" do
    send_result(conn, Accounts.get(scope(conn), id), :account, &Serializer.account/1)
  end

  patch "/accounts/:id" do
    send_result(
      conn,
      Accounts.update(scope(conn), id, conn.body_params),
      :account,
      &Serializer.account/1
    )
  end

  get "/accounts/:id/removal" do
    result = Accounts.removal(scope(conn), id, conn.query_params)
    send_result(conn, result, :removal, &Serializer.account_removal/1)
  end

  delete "/accounts/:id" do
    send_empty(conn, Accounts.delete(scope(conn), id, conn.body_params))
  end

  post "/accounts/:id/balance" do
    result = Ledger.set_balance(scope(conn), id, conn.body_params)
    send_result(conn, result, :balance_change, &Serializer.balance_change/1)
  end

  get "/accounts/:id/activity" do
    result = Reports.account_activity(scope(conn), id, conn.query_params)
    send_result(conn, result, :activity, &Serializer.account_activity/1)
  end

  # Transactions

  get "/transactions" do
    send_page(
      conn,
      Ledger.list(scope(conn), conn.query_params),
      :transactions,
      &Serializer.transaction/1
    )
  end

  get "/transactions/totals" do
    send_result(
      conn,
      Ledger.totals(scope(conn), conn.query_params),
      :totals,
      &Serializer.totals/1
    )
  end

  get "/transactions/suggestion" do
    send_result(
      conn,
      Ledger.suggest(scope(conn), conn.query_params),
      :suggestion,
      &Serializer.suggestion/1
    )
  end

  post "/transactions" do
    send_result(
      conn,
      Ledger.create(scope(conn), conn.body_params),
      :transaction,
      &Serializer.transaction/1,
      201
    )
  end

  post "/transactions/batch" do
    send_result(
      conn,
      Ledger.create_many(scope(conn), conn.body_params),
      :transactions,
      fn transactions -> Enum.map(transactions, &Serializer.transaction/1) end,
      201
    )
  end

  get "/transactions/:id" do
    send_result(conn, Ledger.get(scope(conn), id), :transaction, &Serializer.transaction/1)
  end

  patch "/transactions/:id" do
    result = Ledger.update(scope(conn), id, conn.body_params)
    send_result(conn, result, :transaction, &Serializer.transaction/1)
  end

  # The version may come in the body or, for clients that send no body with
  # DELETE, in the query string.
  delete "/transactions/:id" do
    params = Map.merge(conn.query_params, conn.body_params)
    send_empty(conn, Ledger.delete(scope(conn), id, params))
  end

  # Recurring operations

  get "/recurring" do
    send_list(conn, Recurring.list(scope(conn)), :recurring, &Serializer.recurring/1)
  end

  post "/recurring" do
    result = Recurring.create(scope(conn), conn.body_params)
    send_result(conn, result, :recurring, &Serializer.recurring/1, 201)
  end

  get "/recurring/costs" do
    send_result(conn, Recurring.costs(scope(conn)), :costs, &Serializer.recurring_costs/1)
  end

  get "/recurring/due" do
    result = Recurring.due(scope(conn), conn.query_params)
    send_list(conn, result, :due, &Serializer.due_payment/1)
  end

  patch "/recurring/:id" do
    result = Recurring.update(scope(conn), id, conn.body_params)
    send_result(conn, result, :recurring, &Serializer.recurring/1)
  end

  delete "/recurring/:id" do
    send_empty(conn, Recurring.delete(scope(conn), id))
  end

  post "/recurring/:id/pay" do
    result = Recurring.pay(scope(conn), id, conn.body_params)
    send_result(conn, result, :transaction, &Serializer.transaction/1, 201)
  end

  post "/recurring/:id/skip" do
    result = Recurring.skip(scope(conn), id, conn.body_params)
    send_result(conn, result, :recurring, &Serializer.recurring/1)
  end

  delete "/recurring/:id/skips/:due_on" do
    result = Recurring.unskip(scope(conn), id, due_on)
    send_result(conn, result, :recurring, &Serializer.recurring/1)
  end

  # Categories and tags

  get "/categories" do
    send_list(conn, Categories.list(scope(conn)), :categories, &Serializer.category/1)
  end

  post "/categories" do
    result = Categories.create(scope(conn), conn.body_params)
    send_result(conn, result, :category, &Serializer.category/1, 201)
  end

  patch "/categories/:id" do
    result = Categories.update(scope(conn), id, conn.body_params)
    send_result(conn, result, :category, &Serializer.category/1)
  end

  get "/tags" do
    send_list(conn, Tags.list(scope(conn)), :tags, &Serializer.tag/1)
  end

  post "/tags" do
    send_result(conn, Tags.create(scope(conn), conn.body_params), :tag, &Serializer.tag/1, 201)
  end

  patch "/tags/:id" do
    send_result(conn, Tags.update(scope(conn), id, conn.body_params), :tag, &Serializer.tag/1)
  end

  delete "/tags/:id" do
    send_empty(conn, Tags.delete(scope(conn), id))
  end

  # Budgets and reports

  put "/budgets" do
    send_result(conn, Budgets.set(scope(conn), conn.body_params), :budget, &Serializer.budget/1)
  end

  get "/reports/budget" do
    send_result(
      conn,
      Budgets.report(scope(conn), conn.query_params),
      :report,
      &Serializer.budget_report/1
    )
  end

  get "/reports/income-expense" do
    result = Reports.income_expense(scope(conn), conn.query_params)
    send_result(conn, result, :report, &Serializer.income_expense/1)
  end

  get "/reports/net-worth" do
    send_result(
      conn,
      Reports.net_worth(scope(conn), conn.query_params),
      :report,
      &Serializer.net_worth/1
    )
  end

  get "/reports/net-worth/history" do
    send_result(
      conn,
      Reports.net_worth_history(scope(conn), conn.query_params),
      :report,
      &Serializer.net_worth_history/1
    )
  end

  get "/reports/categories/:id" do
    send_result(
      conn,
      Reports.category_months(scope(conn), id, conn.query_params),
      :report,
      &Serializer.category_months/1
    )
  end

  get "/reports/balances" do
    send_result(
      conn,
      Reports.balances(scope(conn), conn.query_params),
      :report,
      &Serializer.balances/1
    )
  end

  match _ do
    send_json(conn, 404, %{error: "not_found"})
  end

  defp scope(conn), do: conn.assigns.scope
end
