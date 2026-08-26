defmodule Pworldle.GameServer.Player do
  @moduledoc """
  A struct representing a player in a game server.
  """

  # convert this to an ecto schema
  alias Pworldle.GameServer
  alias Pworldle.Helpers

  defstruct [:name, :role, :pid, :avatar_color]
  @type role :: :host | :participant
  @type t :: %__MODULE__{pid: pid(), name: String.t(), role: role(), avatar_color: String.t()}

  @type error_reason :: :name_taken | :duplicate_pid

  @spec create(String.t(), pid(), GameServer.players()) :: {:ok, t()} | {:error, error_reason()}
  def create(name, pid, players) do
    with :ok <- validate_name(name, players),
         :ok <- validate_pid(pid, players) do
      {:ok, %__MODULE__{pid: pid, name: name, role: :participant, avatar_color: Helpers.random_hex_color()}}
    end
  end

  @spec create_host(String.t(), pid()) :: t()
  def create_host(name, pid) do
    %__MODULE__{pid: pid, name: name, role: :host, avatar_color: Helpers.random_hex_color()}
  end

  defp validate_name(name, players) do
    if players |> MapSet.new(&elem(&1, 1).name) |> MapSet.member?(name) do
      {:error, :name_taken}
    else
      :ok
    end
  end

  defp validate_pid(pid, players) do
    if players |> MapSet.new(&elem(&1, 1).pid) |> MapSet.member?(pid) do
      {:error, :duplicate_pid}
    else
      :ok
    end
  end
end
