defmodule Pworldle.Countries do
  alias Pworldle.Country

  @excluded_countries ["fm", "mh", "mp"]

  def list_countries() do
    normalize(Countries.all())
  end

  def get_codes() do
    Enum.map(Countries.all(), & &1.alpha2)
  end

  def get_names() do
    Enum.map(Countries.all(), & &1.name)
  end

  def get_random() do
    Countries.all()
    |> Enum.random()
    |> normalize()
  end

  def get_by_name(name) do
    Countries.all()
    |> Enum.find(&(&1.name == name))
    |> normalize()
  end

  def filter_by(attr, value) do
    normalize(Countries.filter_by(attr, value))
  end

  @spec normalize(map() | [map()]) :: Country.t()
  defp normalize([%{} | _] = countries) do
    Enum.map(countries, &normalize/1)
  end

  defp normalize(%{} = country) do
    %Country{
      code: country.alpha2,
      name: country.name,
      latlng: [country.geo[:latitude], country.geo[:longitude]],
      google_maps: "https://www.google.com/maps/place/#{URI.encode(country.name)}",
      cca3: country.alpha3,
      region: country.region
    }
  end
end
