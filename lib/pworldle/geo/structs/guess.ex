defmodule Pworldle.Guess do
  alias Pworldle.Country
  alias Pworldle.Geo.Structs.{Distance, Bearing}

  defstruct guessed_country: %Country{},
            compared_to: %Country{},
            distance: %Distance{},
            bearing: %Bearing{},
            correct?: false

  @type t :: %__MODULE__{
          guessed_country: Country.t(),
          compared_to: Country.t(),
          distance: Distance.t(),
          bearing: Bearing.t(),
          correct?: boolean()
        }
end
