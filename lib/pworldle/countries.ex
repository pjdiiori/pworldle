defmodule Pworldle.Countries do
  @moduledoc false

  @excluded_countries ["AN", "FM", "MH", "MP", "UM"]

  def list_countries do
    Countries.all()
    |> Enum.reject(&(&1.alpha2 in @excluded_countries))
    |> normalize()
  end

  def get_codes do
    Enum.map(list_countries(), & &1.alpha2)
  end

  def get_names do
    Enum.map(list_countries(), & &1.name)
  end

  def get_random do
    Enum.random(list_countries())
  end

  def get_by_name(name) do
    Enum.find(list_countries(), &(&1.name == name))
  end

  def filter_by(attr, value) do
    normalize(Countries.filter_by(attr, value))
  end

  def hash_country_code(country) do
    :sha |> :crypto.hash(country.code) |> Base.encode16() |> String.downcase()
  end

  @spec normalize(map() | [map()]) :: Pworldle.Country.t()
  defp normalize([%{} | _] = countries) do
    Enum.map(countries, &normalize/1)
  end

  defp normalize(%Countries.Country{} = country) do
    %Pworldle.Country{
      code: String.downcase(country.alpha2),
      name: country.name,
      aliases: country.unofficial_names,
      latlng: [country.geo[:latitude], country.geo[:longitude]],
      google_maps: "https://www.google.com/maps/place/#{URI.encode(country.name)}",
      wiki: "https://en.wikipedia.org/wiki/#{URI.encode(country.name)}",
      cca3: country.alpha3,
      region: country.region
    }
  end
end
