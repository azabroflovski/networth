defmodule Networth.Users do
  @moduledoc """
  User accounts, signing in and sessions.

  One signs in, and up, by a one-time code sent to the email (`send_code/2`,
  `sign_in_with_code/3`): the code proves the address, so invitations by
  email reach their owner. A new email is asked for a name and becomes a
  user, without a workspace (the client has them make one). A password is
  optional, set in the app (`set_password/3`), and then signs in as well
  (`login/4`).

  A session is a signed-in device, presented by a bearer token (only its hash
  is stored). `device` is what is known of the client: `%{user_agent: ..., ip: ...}`.
  """

  alias Networth.{DB, Mail, Params, RateLimit}
  alias Networth.Users.{Session, User}

  @user_columns "id, email, name, inserted_at, password_hash IS NOT NULL AS has_password"
  @code_ttl_minutes 10
  @code_tries 5

  @doc "Creates a user (email, name), without a password."
  def create(params) do
    with {:ok, %{email: email, name: name}} <-
           Params.all(email: email(params), name: Params.string(params, "name", required: true)) do
      DB.transact(fn -> insert_user(email, name) end)
    end
  end

  defp insert_user(email, name) do
    sql = "INSERT INTO users (email, name) VALUES ($1, $2) RETURNING #{@user_columns}"

    case DB.query(sql, [email, name]) do
      {:ok, result} ->
        {:ok, struct!(User, result |> DB.to_maps() |> hd())}

      {:error, error} ->
        case DB.constraint_violation(error) do
          {:unique_violation, "users_email_index"} ->
            Params.invalid("email", :already_exists)

          _ ->
            raise error
        end
    end
  end

  def get(id), do: DB.one("SELECT #{@user_columns} FROM users WHERE id = $1", [id], User)

  @doc """
  Sends a six-digit sign-in code to `email`, replacing any earlier one. The
  same answer whether the email has an account or not. Too many codes for
  an email, or from one client address, are `{:error, {:rate_limited, s}}`.
  """
  def send_code(params, client_ip) do
    limits = Application.fetch_env!(:networth, :code_limits)

    with {:ok, email} <- email(params),
         :ok <- limited({:code_email, email}, limits[:per_email]),
         :ok <- limited({:code_ip, client_ip}, limits[:per_ip]) do
      code = :crypto.strong_rand_bytes(4) |> :binary.decode_unsigned() |> rem(1_000_000)
      code = code |> Integer.to_string() |> String.pad_leading(6, "0")

      DB.query!(
        """
        INSERT INTO login_codes (email, code_hash, attempts, expires_at)
        VALUES ($1, $2, 0, now() + make_interval(mins => $3))
        ON CONFLICT (email) DO UPDATE
          SET code_hash = EXCLUDED.code_hash, attempts = 0, expires_at = EXCLUDED.expires_at
        """,
        [email, code_hash(email, code), @code_ttl_minutes]
      )

      Mail.login_code(email, code)
    end
  end

  defp limited(key, {limit, window}) do
    case RateLimit.check(key, limit) do
      :ok -> RateLimit.record(key, window)
      {:error, retry_after} -> {:error, {:rate_limited, retry_after}}
    end
  end

  @doc """
  Signs in with the code sent to the email: `{:ok, %{user, token, created}}`.
  An email without an account needs a `name` too, and becomes a user; asked
  without one it is `name: :required`, and the code stays good. A wrong code
  counts a try (`code: :wrong`); a spent, old or unknown one is
  `code: :expired`.
  """
  def sign_in_with_code(params, device \\ %{}) do
    with {:ok, %{email: email, code: code}} <-
           Params.all(email: email(params), code: Params.string(params, "code", required: true)) do
      DB.transaction(fn ->
        with :ok <- check_code(email, code),
             {:ok, user, created} <- user_for(email, params) do
          DB.query!("DELETE FROM login_codes WHERE email = $1", [email])
          %{user: user, token: create_session(user.id, device), created: created}
        else
          error -> error
        end
      end)
      |> case do
        {:ok, {:error, _} = error} -> error
        other -> other
      end
    end
  end

  defp check_code(email, code) do
    row =
      DB.one(
        """
        SELECT code_hash, attempts < $2 AND expires_at > now() AS live
        FROM login_codes WHERE email = $1 FOR UPDATE
        """,
        [email, @code_tries]
      )

    cond do
      row == nil or not row.live ->
        Params.invalid("code", :expired)

      :crypto.hash_equals(row.code_hash, code_hash(email, String.trim(code))) ->
        :ok

      true ->
        DB.query!("UPDATE login_codes SET attempts = attempts + 1 WHERE email = $1", [email])
        Params.invalid("code", :wrong)
    end
  end

  defp user_for(email, params) do
    case DB.one("SELECT #{@user_columns} FROM users WHERE email = $1", [email], User) do
      %User{} = user ->
        {:ok, user, false}

      nil ->
        with {:ok, user} <- create(%{"email" => email, "name" => params["name"]}),
             do: {:ok, user, true}
    end
  end

  # Bound to the email, so a code's hash means nothing for another address.
  defp code_hash(email, code), do: :crypto.hash(:sha256, email <> ":" <> code)

  @doc """
  Password login with brute-force protection: too many failed attempts for
  an email, or too many attempts from one client address, are refused with
  `{:error, {:rate_limited, retry_after_seconds}}` before checking the
  password. Returns `{:ok, %{user: user, token: token}}` of a new session.
  """
  def login(email, password, client_ip, user_agent \\ nil) do
    limits = Application.fetch_env!(:networth, :login_limits)
    {ip_limit, ip_window} = limits[:per_ip]
    {email_limit, email_window} = limits[:per_email]
    ip_key = {:login_ip, client_ip}
    email_key = {:login_email, is_binary(email) && normalize_email(email)}

    with :ok <- RateLimit.check(ip_key, ip_limit),
         :ok <- RateLimit.check(email_key, email_limit) do
      RateLimit.record(ip_key, ip_window)

      case authenticate(email, password) do
        {:ok, user} ->
          RateLimit.reset(email_key)
          device = %{user_agent: user_agent, ip: client_ip && to_string(:inet.ntoa(client_ip))}
          {:ok, %{user: user, token: create_session(user.id, device)}}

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
      DB.one("SELECT #{@user_columns}, password_hash FROM users WHERE email = $1", [
        normalize_email(email)
      ])

    cond do
      row && row.password_hash && verify_password(password, row.password_hash) ->
        {:ok, struct!(User, Map.delete(row, :password_hash))}

      row ->
        {:error, :invalid_credentials}

      true ->
        # Spend the same time as a real check so response time does not reveal registered emails.
        hash_password(password)
        {:error, :invalid_credentials}
    end
  end

  def authenticate(_email, _password), do: {:error, :invalid_credentials}

  @doc "Changes the user's name."
  def update_profile(%User{} = user, params) do
    with {:ok, name} <- Params.string(params, "name", required: true) do
      {:ok,
       DB.one(
         "UPDATE users SET name = $2 WHERE id = $1 RETURNING #{@user_columns}",
         [user.id, name],
         User
       )}
    end
  end

  @doc """
  Sets the password: a first one with the session alone (it proves who
  asks), a change after checking the current one (`current_password`).
  Every other session of the user ends; `keep_session` (the id of the one
  asking) stays.
  """
  def set_password(%User{} = user, keep_session, params) do
    with {:ok, %{new: new}} <-
           Params.all(
             current: if(user.has_password, do: current_password(params), else: {:ok, nil}),
             new: password(params)
           ),
         :ok <- check_current(user, params["current_password"]) do
      {:ok, :ok} =
        DB.transaction(fn ->
          DB.query!("UPDATE users SET password_hash = $2 WHERE id = $1", [
            user.id,
            hash_password(new)
          ])

          DB.query!("DELETE FROM user_sessions WHERE user_id = $1 AND id <> $2", [
            user.id,
            keep_session
          ])

          :ok
        end)

      :ok
    end
  end

  defp current_password(params) do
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

  @doc "Starts a session and returns its bearer token. Only the token's hash is stored."
  def create_session(user_id, device \\ %{}) do
    token = :crypto.strong_rand_bytes(32) |> Base.url_encode64(padding: false)
    ttl_seconds = Application.fetch_env!(:networth, :token_ttl_days) * 86_400

    DB.query!(
      """
      INSERT INTO user_sessions (user_id, token_hash, user_agent, ip, expires_at)
      VALUES ($1, $2, $3, $4, now() + make_interval(secs => $5))
      """,
      [
        user_id,
        token_hash(token),
        device[:user_agent] && String.slice(device[:user_agent], 0, 500),
        device[:ip],
        ttl_seconds
      ]
    )

    token
  end

  @doc """
  The live session of a token, `%{id: session_id, user: user}`, or nil. Marks
  the session as seen now, at most every five minutes so that requests do not
  write each time.
  """
  def get_session(token) when is_binary(token) do
    row =
      DB.one(
        """
        SELECT s.id AS session_id, s.last_seen_at < now() - interval '5 minutes' AS stale,
          u.id, u.email, u.name, u.inserted_at, u.password_hash IS NOT NULL AS has_password
        FROM user_sessions s JOIN users u ON u.id = s.user_id
        WHERE s.token_hash = $1 AND s.expires_at > now()
        """,
        [token_hash(token)]
      )

    if row do
      if row.stale,
        do:
          DB.query!("UPDATE user_sessions SET last_seen_at = now() WHERE id = $1", [
            row.session_id
          ])

      %{
        id: row.session_id,
        user: struct!(User, Map.take(row, [:id, :email, :name, :inserted_at, :has_password]))
      }
    end
  end

  @doc "The user's live sessions, most recently seen first; `current` marks `current_id`."
  def list_sessions(%User{} = user, current_id) do
    DB.all(
      """
      SELECT id, user_agent, ip, last_seen_at, inserted_at, id = $2 AS current
      FROM user_sessions WHERE user_id = $1 AND expires_at > now()
      ORDER BY id = $2 DESC, last_seen_at DESC
      """,
      [user.id, current_id],
      Session
    )
  end

  @doc """
  Ends another session of the user (signs that device out). The session asking
  is ended by signing out, not here.
  """
  def end_session(%User{} = user, id, current_id) do
    with id when is_binary(id) <- Params.cast_id(id) || {:error, :not_found},
         :ok <- if(id == current_id, do: Params.invalid("id", :current_session), else: :ok) do
      case DB.query!("DELETE FROM user_sessions WHERE id = $1 AND user_id = $2", [id, user.id]) do
        %{num_rows: 1} -> :ok
        %{num_rows: 0} -> {:error, :not_found}
      end
    end
  end

  @doc "Ends every session of the user except `current_id`; returns how many ended."
  def end_other_sessions(%User{} = user, current_id) do
    %{num_rows: n} =
      DB.query!("DELETE FROM user_sessions WHERE user_id = $1 AND id <> $2", [user.id, current_id])

    n
  end

  @doc "Ends the session `id` (signing out)."
  def delete_session(id) do
    DB.query!("DELETE FROM user_sessions WHERE id = $1", [id])
    :ok
  end

  @doc "Deletes expired sessions; returns how many were deleted."
  def delete_expired_sessions do
    %{num_rows: n} = DB.query!("DELETE FROM user_sessions WHERE expires_at <= now()")
    n
  end

  def normalize_email(email), do: email |> String.trim() |> String.downcase()

  def email(params) do
    with {:ok, email} <- Params.string(params, "email", required: true, max: 254) do
      email = normalize_email(email)

      if Regex.match?(~r/^[^@\s]+@[^@\s]+$/, email),
        do: {:ok, email},
        else: Params.invalid("email", :invalid_email)
    end
  end

  defp password(params) do
    case Map.get(params, "password") do
      p when is_binary(p) and byte_size(p) >= 8 and byte_size(p) <= 256 -> {:ok, p}
      p when is_binary(p) -> Params.invalid("password", :invalid_length, %{min: 8, max: 256})
      _ -> Params.invalid("password", :required)
    end
  end

  defp token_hash(token), do: :crypto.hash(:sha256, token)

  # Format: pbkdf2-sha256$<iterations>$<salt>$<hash>, base64 without padding.
  defp hash_password(password) do
    iterations = Application.fetch_env!(:networth, :password_iterations)
    salt = :crypto.strong_rand_bytes(16)
    hash = :crypto.pbkdf2_hmac(:sha256, password, salt, iterations, 32)
    Enum.join(["pbkdf2-sha256", iterations, b64(salt), b64(hash)], "$")
  end

  defp verify_password(password, encoded) do
    ["pbkdf2-sha256", iterations, salt, hash] = String.split(encoded, "$")
    salt = Base.decode64!(salt, padding: false)
    expected = Base.decode64!(hash, padding: false)
    actual = :crypto.pbkdf2_hmac(:sha256, password, salt, String.to_integer(iterations), 32)
    :crypto.hash_equals(actual, expected)
  end

  defp b64(bin), do: Base.encode64(bin, padding: false)
end
