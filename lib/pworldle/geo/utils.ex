defmodule Pworldle.GeoUtils do
  alias Haversine

  @spec distance(
          coordinates1 :: list(float()),
          coordinates2 :: list(float())
        ) ::
          map()
  def distance(coordinates1, coordinates2) do
    Haversine.distance(
      List.to_tuple(Enum.reverse(coordinates1)),
      List.to_tuple(Enum.reverse(coordinates2))
    )
    |> meters_to_units()
  end

  @spec meters_to_units(distance :: float()) ::
          map()
  def meters_to_units(distance) do
    # this should be a struct
    %{
      km: %{value: Float.round(distance / 1000, 2), units: "kilometers"},
      mi: %{value: Float.round(distance / 1609, 2), units: "miles"},
      m: %{value: Float.round(distance, 2), units: "meters"}
    }
  end

  def distance_percentage(distance) do
    equator_km = 40075
    max_distance = equator_km / 2
    Float.round(100 * (max_distance - distance.km.value) / max_distance, 1)
  end
end
