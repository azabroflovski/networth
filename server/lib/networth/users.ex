defmodule Networth.Users do
  @moduledoc """
  People. A person is their email: proved by a code or by a provider
  vouching for it (`email_verified_at`), which invitations by email rely
  on. How one signs in is `Networth.Auth`'s; a user starts without a
  workspace (the client has them make one). `language` is the one the app
  and its mail speak to them in, a BCP 47 tag; the client sends the one it
  shows, English when none is given. `settings` are how the app shows things
  to them: only what they changed is stored, the rest are the defaults here,
  so a new setting needs no migration.
  """

  alias Networth.{DB, Params}
  alias Networth.Users.User

  @languages ["en", "ru"]

  # Each setting: its default and the values allowed.
  @settings %{"money_format" => {"compact", ["compact", "full"]}}

  def languages, do: @languages

  def get(id), do: DB.one("SELECT #{User.columns()} FROM users WHERE id = $1", [id], User)

  def by_email(email),
    do: DB.one("SELECT #{User.columns()} FROM users WHERE email = $1", [email], User)

  @doc """
  Creates a user (email, name, language), without a password. `verified: true` when
  the email is proved already (a code, a provider vouching for it).
  """
  def create(params, opts \\ []) do
    with {:ok, %{email: email, name: name, language: language}} <-
           Params.all(
             email: email(params),
             name: Params.string(params, "name", required: true),
             language: language(params, default: "en")
           ) do
      sql = """
      INSERT INTO users (email, name, language, email_verified_at)
      VALUES ($1, $2, $3, CASE WHEN $4 THEN now() END)
      RETURNING #{User.columns()}
      """

      case DB.query(sql, [email, name, language, opts[:verified] == true]) do
        {:ok, result} ->
          {:ok, struct!(User, result |> DB.to_maps() |> hd())}

        {:error, error} ->
          case DB.constraint_violation(error) do
            {:unique_violation, "users_email_index"} -> Params.invalid("email", :already_exists)
            _ -> raise error
          end
      end
    end
  end

  @doc "Marks the user's email as proved, if it was not."
  def verify_email(%User{id: id}) do
    DB.query!(
      "UPDATE users SET email_verified_at = now() WHERE id = $1 AND email_verified_at IS NULL",
      [id]
    )

    :ok
  end

  @doc "The user's settings: what they changed over the defaults."
  def settings(%User{settings: own}),
    do: Map.new(@settings, fn {key, {default, _}} -> {key, Map.get(own, key, default)} end)

  @doc """
  Changes the user's name, language or settings, whichever is given; settings
  given are merged into theirs.
  """
  def update_profile(%User{} = user, params) do
    with {:ok, %{name: name, language: language, settings: settings}} <-
           Params.all(
             name: Params.string(params, "name", required: Map.has_key?(params, "name")),
             language: language(params),
             settings: settings_param(params)
           ) do
      {:ok,
       DB.one(
         """
         UPDATE users SET name = coalesce($2, name), language = coalesce($3, language),
           settings = settings || $4
         WHERE id = $1 RETURNING #{User.columns()}
         """,
         [user.id, name, language, settings],
         User
       )}
    end
  end

  # Known settings with allowed values, every error at once.
  defp settings_param(params) do
    case Map.get(params, "settings", %{}) do
      given when is_map(given) ->
        given
        |> Enum.map(fn {key, _} ->
          case @settings do
            %{^key => {_, allowed}} -> {key, Params.one_of(given, key, allowed, required: true)}
            _ -> {key, Params.invalid(key, :unknown_setting)}
          end
        end)
        |> Params.all()
        |> case do
          {:ok, values} ->
            {:ok, values}

          {:error, {:invalid, errors}} ->
            {:error, {:invalid, Map.new(errors, fn {k, e} -> {"settings.#{k}", e} end)}}
        end

      _ ->
        Params.invalid("settings", :not_object)
    end
  end

  @doc "The `language` of `params`, one the app speaks."
  def language(params, opts \\ []), do: Params.one_of(params, "language", @languages, opts)

  def normalize_email(email), do: email |> String.trim() |> String.downcase()

  def email(params) do
    with {:ok, email} <- Params.string(params, "email", required: true, max: 254) do
      email = normalize_email(email)

      if Regex.match?(~r/^[^@\s]+@[^@\s]+$/, email),
        do: {:ok, email},
        else: Params.invalid("email", :invalid_email)
    end
  end
end
