defmodule Pworldle.CountriesFixtures do
  @moduledoc """
  This module defines test helpers for creating
  entities via the `Pworldle.Countries` context.
  """

  @doc """
  Generate a country.
  """
  def country_fixture(attrs \\ %{}) do
    {:ok, country} =
      attrs
      |> Enum.into(%{
        code: "some code",
        name: "some name"
      })
      |> Pworldle.Countries.create_country()

    country
  end
end
