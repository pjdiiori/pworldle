defmodule Pworldle.Repo.Migrations.AddLatLngMapsCca3 do
  use Ecto.Migration

  def up do
    alter table(:countries) do
      add :latlng, {:array, :float}, default: nil
      add :google_maps, :string
      add :cca3, :string
    end
  end

  def down do
    alter table(:countries) do
      remove :latlng, {:array, :float}, default: nil
      remove :google_maps, :string
      remove :cca3, :string
    end
  end
end
