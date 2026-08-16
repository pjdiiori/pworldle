defmodule Pworldle.GameServer.Player do
  @moduledoc """
  A struct representing a player in a game server.
  """
  alias Pworldle.GameServer

  defstruct [:name, :role, :pid]
  @type role :: :host | :participant
  @type t :: %__MODULE__{name: String.t(), role: role(), pid: pid()}

  @type error_reason :: :name_taken | :duplicate_pid

  @spec create(String.t(), pid(), GameServer.players()) :: {:ok, t()} | {:error, error_reason()}
  def create(name, pid, players) do
    with :ok <- validate_name(name, players),
         :ok <- validate_pid(pid, players) do
      {:ok, %__MODULE__{pid: pid, name: name, role: :participant}}
    end
  end

  def create_host(name, pid) do
    %__MODULE__{pid: pid, name: name, role: :host}
  end

  defp validate_name(name, players) do
    if name in Enum.map(players, &elem(&1, 1).name) do
      {:error, :name_taken}
    else
      :ok
    end
  end

  defp validate_pid(pid, players) when is_map_key(players, pid), do: {:error, :duplicate_pid}
  defp validate_pid(_pid, _players), do: :ok
end
