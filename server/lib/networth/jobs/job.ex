defmodule Networth.Jobs.Job do
  @moduledoc """
  A queued piece of background work (table `jobs`): what to run (`kind`,
  `args`), when (`run_at`), how it went (`state`, `attempt`, `errors`,
  `result`). `key` keeps a second pending or running job with it out.
  """

  @type state :: String.t()

  @type t :: %__MODULE__{
          id: String.t(),
          kind: String.t(),
          args: map(),
          key: String.t() | nil,
          state: state(),
          run_at: DateTime.t(),
          attempt: non_neg_integer(),
          max_attempts: pos_integer(),
          errors: [map()],
          result: map() | nil,
          inserted_at: DateTime.t(),
          started_at: DateTime.t() | nil,
          finished_at: DateTime.t() | nil
        }

  defstruct [
    :id,
    :kind,
    :args,
    :key,
    :state,
    :run_at,
    :attempt,
    :max_attempts,
    :errors,
    :result,
    :inserted_at,
    :started_at,
    :finished_at
  ]
end
