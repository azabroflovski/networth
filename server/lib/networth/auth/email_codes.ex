defmodule Networth.Auth.EmailCodes do
  @moduledoc """
  Signing in, and up, by a one-time code sent to the email, which proves the
  address. One live code per email (a new one replaces it); only its hash is
  kept; it lives ten minutes and takes five tries. Sending is rate-limited
  per email and per client address.
  """

  alias Networth.{DB, Mail, Params, RateLimit, Users}
  alias Networth.Auth.Sessions

  @ttl_minutes 10
  @tries 5

  @doc """
  Sends a six-digit code to the email, in `language`. The same answer whether
  it has an account or not; too many codes are `{:error, {:rate_limited,
  seconds}}`. The code is kept only once the mail is sent.
  """
  def send(params, client_ip) do
    limits = Application.fetch_env!(:networth, :code_limits)

    with {:ok, email} <- Users.email(params),
         :ok <- limited({:code_email, email}, limits[:per_email]),
         :ok <- limited({:code_ip, client_ip}, limits[:per_ip]) do
      code =
        :crypto.strong_rand_bytes(4)
        |> :binary.decode_unsigned()
        |> rem(1_000_000)
        |> Integer.to_string()
        |> String.pad_leading(6, "0")

      language = if params["language"] in Users.languages(), do: params["language"], else: "en"

      with :ok <- Mail.login_code(email, code, language), do: keep(email, code)
    end
  end

  defp keep(email, code) do
    DB.query!(
      """
      INSERT INTO email_codes (email, code_hash, attempts, expires_at)
      VALUES ($1, $2, 0, now() + make_interval(mins => $3))
      ON CONFLICT (email) DO UPDATE
        SET code_hash = EXCLUDED.code_hash, attempts = 0, expires_at = EXCLUDED.expires_at
      """,
      [email, code_hash(email, code), @ttl_minutes]
    )

    :ok
  end

  defp limited(key, {limit, window}) do
    case RateLimit.check(key, limit) do
      :ok -> RateLimit.record(key, window)
      {:error, retry_after} -> {:error, {:rate_limited, retry_after}}
    end
  end

  @doc """
  Signs in with the code: `{:ok, %{user, token, created}}`. An email without
  an account needs a `name` too and becomes a user (its email proved); asked
  without one it is `name: :required`, and the code stays good. A wrong code
  counts a try (`code: :wrong`); a spent, old or unknown one is
  `code: :expired`.
  """
  def sign_in(params, device \\ %{}) do
    with {:ok, %{email: email, code: code}} <-
           Params.all(
             email: Users.email(params),
             code: Params.string(params, "code", required: true)
           ) do
      DB.transaction(fn ->
        with :ok <- check(email, code),
             {:ok, user, created} <- user_for(email, params) do
          DB.query!("DELETE FROM email_codes WHERE email = $1", [email])
          %{user: user, token: Sessions.create(user.id, "code", device), created: created}
        end
      end)
      |> case do
        {:ok, {:error, _} = error} -> error
        other -> other
      end
    end
  end

  defp check(email, code) do
    row =
      DB.one(
        """
        SELECT code_hash, attempts < $2 AND expires_at > now() AS live
        FROM email_codes WHERE email = $1 FOR UPDATE
        """,
        [email, @tries]
      )

    cond do
      row == nil or not row.live ->
        Params.invalid("code", :expired)

      :crypto.hash_equals(row.code_hash, code_hash(email, String.trim(code))) ->
        :ok

      true ->
        DB.query!("UPDATE email_codes SET attempts = attempts + 1 WHERE email = $1", [email])
        Params.invalid("code", :wrong)
    end
  end

  # The code proves the email, so an account found by it has it proved too.
  defp user_for(email, params) do
    case Users.by_email(email) do
      nil ->
        with {:ok, user} <-
               Users.create(
                 %{"email" => email, "name" => params["name"], "language" => params["language"]},
                 verified: true
               ),
             do: {:ok, user, true}

      user ->
        :ok = Users.verify_email(user)
        {:ok, user, false}
    end
  end

  # Bound to the email, so a code's hash means nothing for another address.
  defp code_hash(email, code), do: :crypto.hash(:sha256, email <> ":" <> code)
end
