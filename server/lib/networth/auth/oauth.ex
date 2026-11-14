defmodule Networth.Auth.OAuth do
  @moduledoc """
  Signing in through a provider: leaving for it (`start/2`) and coming back
  (`finish/3`), the protocol done by `assent`.

  Leaving stores the attempt (`oauth_requests`), found by the hash of its
  state; the state also goes to the browser in a cookie, and coming back
  must bring both: the sign-in is bound to the browser that began it. An
  attempt lives ten minutes and is spent on return. `return_to` is a path
  in the app only. With `user` (signed in) the provider is linked to them;
  `language`, the sign-in screen's, is a new person's.
  """

  alias Networth.{DB, Users}
  alias Networth.Auth.{Identities, Providers, Sessions}

  @ttl_minutes 10

  @doc """
  `{:ok, %{url, state}}`: send the person to `url`, keep `state` in the
  browser.
  """
  def start(name, opts) do
    with {:ok, provider} <- Providers.fetch(name),
         {:ok, language} <- Users.language(%{"language" => opts[:language]}),
         {:ok, %{url: url, session_params: params}} <-
           provider.strategy.authorize_url(Providers.config(provider, opts[:redirect_uri])) do
      {state, kept} = Map.pop(params, :state)

      DB.query!(
        """
        INSERT INTO oauth_requests
          (state_hash, provider, session_params, return_to, user_id, language, expires_at)
        VALUES ($1, $2, $3, $4, $5, $6, now() + make_interval(mins => $7))
        """,
        [
          hash(state),
          name,
          kept,
          return_to(opts[:return_to]),
          opts[:user] && opts[:user].id,
          language,
          @ttl_minutes
        ]
      )

      {:ok, %{url: url, state: state}}
    end
  end

  @doc """
  Back from the provider: `{:ok, %{user, created, token, return_to}}` (a new
  session; none when linking), or `{:error, reason, return_to}`.
  """
  def finish(name, params, opts) do
    state = params["state"]

    with true <- is_binary(state) and state == opts[:browser_state],
         %{} = attempt <- take(name, state) do
      case come_back(name, params, attempt, state, opts) do
        {:ok, result} -> {:ok, Map.put(result, :return_to, attempt.return_to)}
        {:error, reason} -> {:error, reason, attempt.return_to}
      end
    else
      _ -> {:error, :invalid_state, nil}
    end
  end

  defp come_back(name, params, attempt, state, opts) do
    linking = attempt.user_id && Users.get(attempt.user_id)

    session_params =
      for {k, v} <- attempt.session_params,
          into: %{state: state},
          do: {String.to_existing_atom(k), v}

    with {:ok, provider} <- Providers.fetch(name),
         {:ok, %{user: said}} <-
           provider
           |> Providers.config(opts[:redirect_uri])
           |> Keyword.put(:session_params, session_params)
           |> provider.strategy.callback(params)
           |> provider_result(),
         {:ok, %{user: user, created: created}} <-
           Identities.sign_in(name, Providers.claims(said),
             trusts_email: provider.trusts_email,
             user: linking,
             language: attempt.language
           ) do
      token = unless linking, do: Sessions.create(user.id, name, opts[:device] || %{})
      {:ok, %{user: user, created: created, token: token}}
    end
  end

  # The person cancelled or the provider refused: said as one reason.
  defp provider_result({:ok, _} = ok), do: ok

  defp provider_result({:error, %Assent.Strategy.CallbackError{}}),
    do: {:error, :cancelled}

  defp provider_result({:error, _}), do: {:error, :provider_failed}

  defp take(name, state) do
    DB.one(
      """
      DELETE FROM oauth_requests
      WHERE state_hash = $1 AND provider = $2 AND expires_at > now()
      RETURNING session_params, return_to, user_id, language
      """,
      [hash(state), name]
    )
  end

  # Only a path within the app: never another site.
  defp return_to("/" <> rest = path) do
    if String.starts_with?(rest, ["/", "\\"]) or String.contains?(path, ["\n", "\r"]),
      do: nil,
      else: path
  end

  defp return_to(_), do: nil

  defp hash(state), do: :crypto.hash(:sha256, state)
end
