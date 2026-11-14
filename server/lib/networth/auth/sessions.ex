defmodule Networth.Auth.Sessions do
  @moduledoc """
  Signed-in devices. A session is presented by a bearer token (or the session
  cookie holding it), of which only a hash is stored; it remembers how it
  signed in (`method`: "code", "password" or a provider).
  """

  alias Networth.{DB, Params}
  alias Networth.Auth.Session
  alias Networth.Users.User

  @doc "Starts a session and returns its bearer token."
  def create(user_id, method, device \\ %{}) do
    token = :crypto.strong_rand_bytes(32) |> Base.url_encode64(padding: false)
    ttl_seconds = Application.fetch_env!(:networth, :token_ttl_days) * 86_400

    DB.query!(
      """
      INSERT INTO user_sessions (user_id, token_hash, method, user_agent, ip, expires_at)
      VALUES ($1, $2, $3, $4, $5, now() + make_interval(secs => $6))
      """,
      [
        user_id,
        token_hash(token),
        method,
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
  def get(token) when is_binary(token) do
    row =
      DB.one(
        """
        SELECT s.id AS session_id, s.last_seen_at < now() - interval '5 minutes' AS stale,
          #{User.columns("u")}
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

      %{id: row.session_id, user: struct!(User, Map.drop(row, [:session_id, :stale]))}
    end
  end

  @doc "The user's live sessions, most recently seen first; `current` marks `current_id`."
  def list(%User{} = user, current_id) do
    DB.all(
      """
      SELECT id, method, user_agent, ip, last_seen_at, inserted_at, id = $2 AS current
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
  def end_one(%User{} = user, id, current_id) do
    with id when is_binary(id) <- Params.cast_id(id) || {:error, :not_found},
         :ok <- if(id == current_id, do: Params.invalid("id", :current_session), else: :ok) do
      case DB.query!("DELETE FROM user_sessions WHERE id = $1 AND user_id = $2", [id, user.id]) do
        %{num_rows: 1} -> :ok
        %{num_rows: 0} -> {:error, :not_found}
      end
    end
  end

  @doc "Ends every session of the user except `current_id`; returns how many ended."
  def end_others(%User{} = user, current_id) do
    %{num_rows: n} =
      DB.query!(
        "DELETE FROM user_sessions WHERE user_id = $1 AND id IS DISTINCT FROM $2",
        [user.id, current_id]
      )

    n
  end

  @doc "Ends the session `id` (signing out)."
  def delete(id) do
    DB.query!("DELETE FROM user_sessions WHERE id = $1", [id])
    :ok
  end

  @doc "Deletes expired sessions; returns how many were deleted."
  def delete_expired do
    %{num_rows: n} = DB.query!("DELETE FROM user_sessions WHERE expires_at <= now()")
    n
  end

  defp token_hash(token), do: :crypto.hash(:sha256, token)
end
