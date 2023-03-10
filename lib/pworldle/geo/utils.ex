defmodule Pworldle.GeoUtils do
  import Math
  alias Haversine
  alias Exmoji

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

  @spec bearing(coordinates1 :: list(float()), coordinates2 :: list(float())) :: map()
  def bearing(coordinates1, coordinates2) do
    # convert latitude / longitude from degrees into radians
    lat1 = deg2rad(List.first(coordinates1))
    lng1 = deg2rad(List.last(coordinates1))
    lat2 = deg2rad(List.first(coordinates2))
    lng2 = deg2rad(List.last(coordinates2))

    # calculate bearing in radians
    bearing =
      atan2(
        sin(lng2 - lng1) * cos(lat2),
        cos(lat1) * sin(lat2) - sin(lat1) * cos(lat2) * cos(lng2 - lng1)
      )

    # convert radian to (positive) degrees
    Integer.mod(round(bearing * (180 / pi())) + 360, 360)
    |> degrees_to_compass_direction()
  end

  def degrees_to_compass_direction(degrees) do
    compass = [
      %{
        range: range(15, 59),
        name: "north-east",
        emoji: Exmoji.from_short_name("arrow_upper_right")
      },
      %{range: range(75, 29), name: "east", emoji: Exmoji.from_short_name("arrow_right")},
      %{
        range: range(105, 59),
        name: "south-east",
        emoji: Exmoji.from_short_name("arrow_lower_right")
      },
      %{range: range(165, 29), name: "south", emoji: Exmoji.from_short_name("arrow_down")},
      %{
        range: range(195, 59),
        name: "south-west",
        emoji: Exmoji.from_short_name("arrow_lower_left")
      },
      %{range: range(255, 29), name: "west", emoji: Exmoji.from_short_name("arrow_left")},
      %{
        range: range(285, 59),
        name: "north-west",
        emoji: Exmoji.from_short_name("arrow_upper_left")
      }
    ]

    direction = Enum.find(compass, fn direction -> degrees in direction.range end)

    with nil <- direction do
      %{name: "north", emoji: Exmoji.from_short_name("arrow_up")}
    else
      _ -> direction
    end
  end

  defp range(start, spread) do
    start..(start + spread)
  end
end
