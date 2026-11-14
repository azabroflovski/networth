defmodule Networth.Auth.Session do
  @moduledoc """
  A signed-in device of a user. `method` is how it signed in ("code",
  "password" or a provider); `user_agent` and `ip` are as seen at sign-in,
  `last_seen_at` is refreshed at most every few minutes, `current` marks the
  session the request came with.
  """

  @type t :: %__MODULE__{
          id: String.t(),
          method: String.t(),
          user_agent: String.t() | nil,
          ip: String.t() | nil,
          last_seen_at: DateTime.t(),
          inserted_at: DateTime.t(),
          current: boolean()
        }

  defstruct [:id, :method, :user_agent, :ip, :last_seen_at, :inserted_at, :current]
end
