defmodule Pworldle.Geo.Structs.Distance do
  @moduledoc """
  Representation of distance between two points

    m: meters,
    k: kilometers,
    mi: miles,
    p: percentage
  """
  defstruct [:m, :km, :mi, :p]

  @type t :: %__MODULE__{m: unit, km: unit, mi: unit, p: unit}

  @type unit :: %{value: Float.t(), unit: String.t()}
end
