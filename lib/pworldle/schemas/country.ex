defmodule Pworldle.Country do
  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{}
  schema "countries" do
    field :code, :string
    field :name, :string
    field :latlng, {:array, :float}
    field :google_maps, :string
    field :cca3, :string

    timestamps()
  end

  @doc false
  def changeset(country, attrs) do
    country
    |> cast(attrs, [:name, :code, :google_maps, :latlng, :cca3])
    |> validate_required([:name, :code, :google_maps, :latlng, :cca3])
  end
end
