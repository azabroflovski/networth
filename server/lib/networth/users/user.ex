defmodule Networth.Users.User do
  @moduledoc """
  A person's account. The password hash never leaves `Networth.Users`;
  `has_password` tells whether one is set (signing in by a code needs none).
  """

  @type t :: %__MODULE__{
          id: String.t(),
          email: String.t(),
          name: String.t(),
          inserted_at: DateTime.t(),
          has_password: boolean()
        }

  defstruct [:id, :email, :name, :inserted_at, :has_password]
end
