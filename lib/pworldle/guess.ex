defmodule Pworldle.Guess do
  @moduledoc false
  alias Pworldle.Country
  alias Pworldle.Geo.Structs.Bearing
  alias Pworldle.Geo.Structs.Distance

  defstruct guessed_country: %Country{},
            answer_country: %Country{},
            distance: %Distance{},
            bearing: %Bearing{},
            correct?: false

  @type t :: %__MODULE__{
          guessed_country: Country.t(),
          answer_country: Country.t(),
          distance: Distance.t(),
          bearing: Bearing.t(),
          correct?: boolean()
        }
end
