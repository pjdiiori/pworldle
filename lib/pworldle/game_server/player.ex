defmodule Pworldle.GameServer.Player do
  @moduledoc """
  A schema representing a player in a game server.
  """

  use Ecto.Schema

  import Ecto.Changeset

  alias Pworldle.Helpers

  @type t :: %__MODULE__{}

  @primary_key false
  embedded_schema do
    field(:pid, :any, virtual: true)
    field(:name, :string)
    field(:role, Ecto.Enum, values: [:host, :participant])
    field(:avatar_color, :string)
  end

  @spec create(map(), %{term() => t()}) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  def create(attrs, players) do
    attrs
    |> changeset(players)
    |> apply_action(:create)
  end

  @spec create_host(map()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  def create_host(attrs) do
    attrs
    |> host_changeset()
    |> apply_action(:create)
  end

  @spec changeset(map(), %{term() => t()}) :: Ecto.Changeset.t()
  defp changeset(attrs, players) do
    %__MODULE__{}
    |> cast(attrs, [:pid, :name])
    |> put_change(:avatar_color, Helpers.random_hex_color())
    |> put_change(:role, :participant)
    |> validate_required([:pid, :name, :role, :avatar_color])
    |> validate_length(:name, max: 24, message: "Too long. Max 24 characters")
    |> validate_exclusion(:name, players |> Map.values() |> Enum.map(& &1.name), message: "name already taken")
    |> validate_exclusion(:pid, Map.keys(players), message: "duplicate pid")
    |> validate_change(:pid, &if(is_pid(&2), do: [], else: [{&1, "must be a pid"}]))
  end

  @spec host_changeset(map()) :: Ecto.Changeset.t()
  defp host_changeset(attrs) do
    %__MODULE__{}
    |> cast(attrs, [:pid, :name])
    |> put_change(:avatar_color, Helpers.random_hex_color())
    |> put_change(:role, :host)
    |> validate_required([:pid, :name, :role, :avatar_color])
    |> validate_length(:name, max: 24, message: "Too long. Max 24 characters")
    |> validate_change(:pid, &if(is_pid(&2), do: [], else: [{&1, "must be a pid"}]))
  end
end
