defmodule Pworldle.Guess do
  alias Pworldle.Country
  alias Pworldle.Geo.Structs.{Distance, Bearing}

  defstruct [:guessed_country, :compared_to, :distance, :bearing, :correct?]

  @type t :: %__MODULE__{
          guessed_country: %Country{},
          compared_to: %Country{},
          distance: %Distance{},
          bearing: %Bearing{},
          correct?: boolean()
        }
end
