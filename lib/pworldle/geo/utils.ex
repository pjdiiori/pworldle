defmodule Pworldle.GeoUtils do
  import Math
  alias Pworldle.Country
  alias Pworldle.Geo.Structs.Distance
  alias Pworldle.Geo.Structs.Bearing
  alias Haversine
  alias Exmoji

  @spec distance(
          from_country :: %Country{},
          to_country :: %Country{}
        ) ::
          %Distance{}
  def distance(%{latlng: from_latlng}, %{latlng: to_latlng}) do
    from_latlng
    |> Enum.reverse()
    |> List.to_tuple()
    |> Haversine.distance(List.to_tuple(Enum.reverse(to_latlng)))
    |> meters_to_units()
  end

  @spec meters_to_units(distance :: Float.t()) ::
          %Distance{}
  defp meters_to_units(distance) do
    # this should be a struct
    %Distance{
      m: %{value: Float.round(distance, 2), units: "meters"},
      km: %{value: Float.round(distance / 1000, 2), units: "kilometers"},
      mi: %{value: Float.round(distance / 1609, 2), units: "miles"},
      p: %{value: distance_percentage(Float.round(distance / 1000, 2)), units: "%"}
    }
  end

  # distance in km
  @spec distance_percentage(Float.t()) :: Float.t()
  defp distance_percentage(distance) do
    equator_km = 40075
    max_distance = equator_km / 2
    Float.round(100 * (max_distance - distance) / max_distance, 1)
  end

  @spec bearing(from_country :: %Country{}, to_country :: %Country{}) :: %Bearing{}
  def bearing(%{latlng: from_latlng}, %{latlng: to_latlng}) do
    # convert latitude / longitude from degrees into radians
    [lat1, lng1] = Enum.map(from_latlng, &deg2rad/1)
    [lat2, lng2] = Enum.map(to_latlng, &deg2rad/1)

    # calculate bearing in radians
    atan2(
      sin(lng2 - lng1) * cos(lat2),
      cos(lat1) * sin(lat2) - sin(lat1) * cos(lat2) * cos(lng2 - lng1)
    )
    # convert back to degrees -> 0°..360°
    |> Kernel.*(180 / pi())
    |> round()
    |> Kernel.+(360)
    |> Integer.mod(360)
    # express as compass direction, eg. "north-west"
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
      %Bearing{name: "north", emoji: Exmoji.from_short_name("arrow_up"), degrees: degrees}
    else
      %{name: name, emoji: emoji} -> %Bearing{name: name, emoji: emoji, degrees: degrees}
    end
  end

  defp range(start, spread) do
    start..(start + spread)
  end
end
