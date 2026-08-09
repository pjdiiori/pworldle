defmodule Pworldle.GameRoom.Round do
  @moduledoc false
  defstruct [:number, :country]
  @type t :: %__MODULE__{number: integer(), country: Pworldle.Country.t()}
end
