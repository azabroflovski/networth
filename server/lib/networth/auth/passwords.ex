defmodule Networth.Auth.Passwords do
  @moduledoc """
  A password, if the person set one: signing in with it (with brute-force
  protection), setting a first one, changing and removing it. A wrong and a
  missing password answer alike, so it does not tell who has one. Stored as
  PBKDF2-HMAC-SHA256.
  """

  alias Networth.{DB, Params, RateLimit, Users}
  alias Networth.Auth.Sessions
  alias Networth.Users.User

  @doc """
  Signs in with a password: `{:ok, %{user, token}}`. Too many failed
  attempts for an email, or attempts from one client address, are refused
  with `{:error, {:rate_limited, retry_after_seconds}}` before checking.
  """
  def login(email, password, client_ip, user_agent \\ nil) do
    limits = Application.fetch_env!(:networth, :login_limits)
    {ip_limit, ip_window} = limits[:per_ip]
    {email_limit, email_window} = limits[:per_email]
    ip_key = {:login_ip, client_ip}
    email_key = {:login_email, is_binary(email) && Users.normalize_email(email)}

    with :ok <- RateLimit.check(ip_key, ip_limit),
         :ok <- RateLimit.check(email_key, email_limit) do
      RateLimit.record(ip_key, ip_window)

      case authenticate(email, password) do
        {:ok, user} ->
          RateLimit.reset(email_key)
          device = %{user_agent: user_agent, ip: client_ip && to_string(:inet.ntoa(client_ip))}
          {:ok, %{user: user, token: Sessions.create(user.id, "password", device)}}

        error ->
          RateLimit.record(email_key, email_window)
          error
      end
    else
      {:error, retry_after} -> {:error, {:rate_limited, retry_after}}
    end
  end

  def authenticate(email, password) when is_binary(email) and is_binary(password) do
    row =
      DB.one("SELECT #{User.columns()}, password_hash FROM users WHERE email = $1", [
        Users.normalize_email(email)
      ])

    if row && row.password_hash && verify(password, row.password_hash) do
      {:ok, struct!(User, Map.delete(row, :password_hash))}
    else
      # Spend the same time as a real check so response time does not
      # reveal who is registered or has a password.
      unless row && row.password_hash, do: hash(password)
      {:error, :invalid_credentials}
    end
  end

  def authenticate(_email, _password), do: {:error, :invalid_credentials}

  @doc """
  Sets the password: a first one with the session alone (it proves who
  asks), a change after checking the current one (`current_password`).
  Every other session of the user ends; `keep_session` stays.
  """
  def set(%User{} = user, keep_session, params) do
    with {:ok, %{new: new}} <-
           Params.all(
             current: if(user.has_password, do: current(params), else: {:ok, nil}),
             new: password(params)
           ),
         :ok <- check_current(user, params["current_password"]) do
      write(user, keep_session, hash(new))
    end
  end

  @doc "Removes the password: the person signs in by a code (or a provider)."
  def remove(%User{} = user, keep_session), do: write(user, keep_session, nil)

  defp write(user, keep_session, password_hash) do
    {:ok, :ok} =
      DB.transaction(fn ->
        DB.query!("UPDATE users SET password_hash = $2 WHERE id = $1", [user.id, password_hash])
        Sessions.end_others(user, keep_session)
        :ok
      end)

    :ok
  end

  defp current(params) do
    case Map.get(params, "current_password") do
      p when is_binary(p) and p != "" -> {:ok, p}
      _ -> Params.invalid("current_password", :required)
    end
  end

  defp check_current(%User{has_password: false}, _password), do: :ok

  defp check_current(user, password) do
    case authenticate(user.email, password) do
      {:ok, _} -> :ok
      {:error, :invalid_credentials} -> Params.invalid("current_password", :wrong_password)
    end
  end

  defp password(params) do
    case Map.get(params, "password") do
      p when is_binary(p) and byte_size(p) >= 8 and byte_size(p) <= 256 -> {:ok, p}
      p when is_binary(p) -> Params.invalid("password", :invalid_length, %{min: 8, max: 256})
      _ -> Params.invalid("password", :required)
    end
  end

  # Format: pbkdf2-sha256$<iterations>$<salt>$<hash>, base64 without padding.
  defp hash(password) do
    iterations = Application.fetch_env!(:networth, :password_iterations)
    salt = :crypto.strong_rand_bytes(16)
    hash = :crypto.pbkdf2_hmac(:sha256, password, salt, iterations, 32)
    Enum.join(["pbkdf2-sha256", iterations, b64(salt), b64(hash)], "$")
  end

  defp verify(password, encoded) do
    ["pbkdf2-sha256", iterations, salt, hash] = String.split(encoded, "$")
    salt = Base.decode64!(salt, padding: false)
    expected = Base.decode64!(hash, padding: false)
    actual = :crypto.pbkdf2_hmac(:sha256, password, salt, String.to_integer(iterations), 32)
    :crypto.hash_equals(actual, expected)
  end

  defp b64(bin), do: Base.encode64(bin, padding: false)
end
