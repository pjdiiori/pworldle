defmodule Pworldle.Country do
  @moduledoc false
  defstruct [
    :code,
    :name,
    :aliases,
    :latlng,
    :google_maps,
    :cca3,
    :region
  ]

  @type t :: %__MODULE__{
          code: String.t(),
          name: String.t(),
          aliases: [String.t()],
          latlng: List.t(float()),
          google_maps: String.t(),
          cca3: String.t(),
          region: String.t()
        }
end
