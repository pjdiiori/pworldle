defmodule Pworldle.Geo.Structs.Distance do
  @moduledoc """
  Representation of distance between two points

    m: meters,
    k: kilometers,
    mi: miles,
    p: percentage
  """
  defstruct m: %{value: 0.0, units: "m"},
            km: %{value: 0.0, units: "km"},
            mi: %{value: 0.0, units: "km"},
            p: %{value: 0.0, units: "%"}

  @type t :: %__MODULE__{
          m: %{value: float(), units: String.t()},
          km: %{value: float(), units: String.t()},
          mi: %{value: float(), units: String.t()},
          p: %{value: float(), units: String.t()}
        }
end
