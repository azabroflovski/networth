defmodule Networth.Auth.Identities do
  @moduledoc """
  Who a provider's sign-in is, by the same rules for every provider.

  `claims` are what the provider said, already in one shape:
  `%{subject, email, email_verified, name}`. `trusts_email` is whether its
  word on an email is good enough to link by it (Google and GitHub
  say whether they checked it).

    1. Known `(provider, subject)` -> that person.
    2. Signed in already (`user` given) -> linked to them.
    3. A trusted, verified email of an account -> linked to it.
    4. A trusted, verified email of nobody -> a new person with it.
    5. Otherwise -> `{:error, :email_unconfirmed}`: the email is proved by
       a code first.

  A provider is linked to a person once; one identity belongs to one person.
  """

  alias Networth.{DB, Params, Users}
  alias Networth.Auth.Identity
  alias Networth.Users.User

  @doc """
  The person of a provider's sign-in: `{:ok, %{user, created}}`, or
  `{:error, :email_unconfirmed | :identity_taken | :provider_linked}`.
  """
  def sign_in(provider, claims, opts \\ []) do
    DB.transact(fn ->
      case find(provider, claims.subject) do
        %Identity{} = identity -> known(identity, claims, opts[:user])
        nil -> unknown(provider, claims, opts)
      end
    end)
  end

  defp known(identity, claims, user) do
    cond do
      user && user.id != identity.user_id ->
        {:error, :identity_taken}

      true ->
        DB.query!(
          """
          UPDATE user_identities SET email = $2, email_verified = $3, last_used_at = now()
          WHERE id = $1
          """,
          [identity.id, email(claims), claims.email_verified == true]
        )

        {:ok, %{user: Users.get(identity.user_id), created: false}}
    end
  end

  defp unknown(provider, claims, opts) do
    trusted =
      opts[:trusts_email] == true and claims.email_verified == true and email(claims) != nil

    cond do
      opts[:user] ->
        link(opts[:user], provider, claims, false)

      not trusted ->
        {:error, :email_unconfirmed}

      user = Users.by_email(email(claims)) ->
        :ok = Users.verify_email(user)
        link(user, provider, claims, false)

      true ->
        name = present(claims[:name]) || email(claims) |> String.split("@") |> hd()

        with {:ok, user} <-
               Users.create(
                 %{"email" => email(claims), "name" => name, "language" => opts[:language]},
                 verified: true
               ),
             do: link(user, provider, claims, true)
    end
  end

  defp link(%User{} = user, provider, claims, created) do
    sql = """
    INSERT INTO user_identities (user_id, provider, subject, email, email_verified)
    VALUES ($1, $2, $3, $4, $5)
    """

    case DB.query(sql, [
           user.id,
           provider,
           claims.subject,
           email(claims),
           claims.email_verified == true
         ]) do
      {:ok, _} ->
        {:ok, %{user: user, created: created}}

      {:error, error} ->
        case DB.constraint_violation(error) do
          {:unique_violation, "user_identities_user_index"} -> {:error, :provider_linked}
          {:unique_violation, "user_identities_subject_index"} -> {:error, :identity_taken}
          _ -> raise error
        end
    end
  end

  @doc "The person's providers, in the order linked."
  def list(%User{} = user) do
    DB.all(
      "SELECT * FROM user_identities WHERE user_id = $1 ORDER BY inserted_at",
      [user.id],
      Identity
    )
  end

  @doc """
  Unlinks a provider. Signing in by a code to the email always stays, so the
  person is never left without a way in.
  """
  def unlink(%User{} = user, id) do
    with id when is_binary(id) <- Params.cast_id(id) || {:error, :not_found} do
      case DB.query!("DELETE FROM user_identities WHERE id = $1 AND user_id = $2", [id, user.id]) do
        %{num_rows: 1} -> :ok
        %{num_rows: 0} -> {:error, :not_found}
      end
    end
  end

  defp find(provider, subject),
    do:
      DB.one(
        "SELECT * FROM user_identities WHERE provider = $1 AND subject = $2 FOR UPDATE",
        [provider, subject],
        Identity
      )

  defp email(%{email: email}) when is_binary(email), do: Users.normalize_email(email)
  defp email(_claims), do: nil

  defp present(value) when is_binary(value),
    do: if(String.trim(value) != "", do: String.trim(value))

  defp present(_value), do: nil
end
