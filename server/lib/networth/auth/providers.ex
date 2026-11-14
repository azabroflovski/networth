defmodule Networth.Auth.Providers do
  @moduledoc """
  The providers one may sign in with, each an `assent` strategy and whether
  its word on an email is good enough to link by it (`trusts_email`). A
  provider is on once its keys are set (`config :networth, :providers`,
  from the environment); a new one is a line here and its keys.

  What a provider says of the person comes back in one shape:
  `%{subject, email, email_verified, name}`.
  """

  @providers [
    google: [strategy: Assent.Strategy.Google, trusts_email: true],
    apple: [strategy: Assent.Strategy.Apple, trusts_email: true],
    # Its tokens may carry an email nobody proved ("nOAuth"): never linked by it.
    microsoft: [strategy: Assent.Strategy.AzureAD, trusts_email: false]
  ]

  @doc "Every provider and whether it is on, for the sign-in page."
  def list do
    for {key, _} <- @providers, do: %{key: Atom.to_string(key), enabled: keys(key) != nil}
  end

  @doc "A provider that is on: `{:ok, provider}`, or `{:error, :not_found}`."
  def fetch(name) when is_binary(name) do
    with {key, settings} <- Enum.find(@providers, fn {key, _} -> Atom.to_string(key) == name end),
         keys when is_list(keys) <- keys(key) do
      {:ok,
       %{
         name: name,
         strategy: settings[:strategy],
         trusts_email: settings[:trusts_email],
         keys: keys
       }}
    else
      _ -> {:error, :not_found}
    end
  end

  @doc "The strategy's config: the keys, where to come back, PKCE and a nonce."
  def config(provider, redirect_uri) do
    provider.keys ++
      [
        redirect_uri: redirect_uri,
        code_verifier: true,
        nonce: true,
        http_adapter: Application.get_env(:networth, :http_adapter, Assent.HTTPAdapter.Req)
      ]
  end

  @doc "What the provider said of the person, in one shape."
  def claims(user) do
    %{
      subject: user["sub"],
      email: user["email"],
      # Apple says "true" as a string.
      email_verified: user["email_verified"] in [true, "true"],
      name: user["name"]
    }
  end

  defp keys(key) do
    keys = :networth |> Application.get_env(:providers, []) |> Keyword.get(key)
    if keys && keys[:client_id], do: keys
  end
end
