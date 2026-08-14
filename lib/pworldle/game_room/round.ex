defmodule Pworldle.GameRoom.Round do
  @moduledoc false

  alias Pworldle.GameRoom

  defstruct [:number, :country]
  @type t :: %__MODULE__{number: integer(), country: Pworldle.Country.t()}

  @spec new(GameRoom.t()) :: t()
  def new(%GameRoom{current_round: current_round, answers: answers}) do
    %__MODULE__{number: current_round, country: answers[current_round]}
  end
end
