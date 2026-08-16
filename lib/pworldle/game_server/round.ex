defmodule Pworldle.GameServer.Round do
  @moduledoc false

  alias Pworldle.GameServer

  defstruct [:number, :country]
  @type t :: %__MODULE__{number: integer(), country: Pworldle.Country.t()}

  @spec new(GameServer.t()) :: t()
  def new(%GameServer{current_round: current_round, answers: answers}) do
    %__MODULE__{number: current_round, country: answers[current_round]}
  end
end
