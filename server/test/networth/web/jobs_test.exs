defmodule Networth.Web.JobsTest do
  @moduledoc "What the app does by itself for a workspace, and asking for it, over HTTP."
  use Networth.ConnCase

  test "list the visible jobs, ask for a run, then wait" do
    {token, ws} = register("jobs@example.com")
    base = "/api/workspaces/#{ws}/jobs"

    assert {200, %{"jobs" => [rates, recurring]}} = request(:get, base, nil, token)

    assert %{"kind" => "rates.fetch", "last_run_at" => nil, "running" => false} = rates

    assert %{"kind" => "recurring.post", "posted" => 0, "failed" => false} = recurring

    assert {200, %{"job" => %{"kind" => "recurring.post", "running" => true}}} =
             request(:post, "#{base}/recurring.post/run", nil, token)

    assert {429, %{"error" => "rate_limited"}} =
             request(:post, "#{base}/recurring.post/run", nil, token)

    assert {404, _} = request(:post, "#{base}/sessions.expire/run", nil, token)
  end
end
