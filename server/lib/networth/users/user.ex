defmodule Networth.Users.User do
  @moduledoc """
  A person's account. The password hash never leaves `Networth.Users`;
  `has_password` tells whether one is set (signing in by a code needs none).
  """

  @type t :: %__MODULE__{
          id: String.t(),
          email: String.t(),
          name: String.t(),
          language: String.t(),
          settings: map(),
          inserted_at: DateTime.t(),
          has_password: boolean()
        }

  defstruct [:id, :email, :name, :language, :settings, :inserted_at, :has_password]

  @doc "The columns of a user, of the table aliased `table`."
  def columns(table \\ "users"),
    do:
      "#{table}.id, #{table}.email, #{table}.name, #{table}.language, #{table}.settings, " <>
        "#{table}.inserted_at, " <>
        "#{table}.password_hash IS NOT NULL AS has_password"
end
