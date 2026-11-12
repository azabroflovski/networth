defmodule Networth.People.Person do
  @moduledoc "A person the user lends to or borrows from; their debts are accounts."

  @type t :: %__MODULE__{
          id: String.t(),
          workspace_id: String.t(),
          name: String.t(),
          description: String.t() | nil,
          inserted_at: DateTime.t()
        }

  defstruct [:id, :workspace_id, :name, :description, :inserted_at]
end
