defmodule Networth.Auth.Identity do
  @moduledoc """
  A way in through a provider: the person as the provider knows them.
  `subject` is the provider's lasting id; `email` and `email_verified` are
  what it said at the last sign-in.
  """

  @type t :: %__MODULE__{
          id: String.t(),
          user_id: String.t(),
          provider: String.t(),
          subject: String.t(),
          email: String.t() | nil,
          email_verified: boolean(),
          inserted_at: DateTime.t(),
          last_used_at: DateTime.t()
        }

  defstruct [
    :id,
    :user_id,
    :provider,
    :subject,
    :email,
    :email_verified,
    :inserted_at,
    :last_used_at
  ]
end
