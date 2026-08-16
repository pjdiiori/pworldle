defmodule Pworldle.GameServer.PubSub do
  @moduledoc false

  alias Pworldle.GameServerId
  alias PworldleWeb.Endpoint

  @doc """
  Create a topic for a given GameServerId
  """
  @spec topic(GameServerId.t()) :: String.t()
  def topic(game_server_id), do: "game_server:#{game_server_id}"

  @doc """
  Broadcast an event with a message for a GameServer's topic
  """
  @spec pub(GameServerId.t(), String.t(), term()) :: :ok | {:error, term()}
  def pub(game_server_id, event, msg) do
    game_server_id |> topic() |> Endpoint.broadcast(event, msg)
  end

  @doc """
  Subscribe to a GameServer's topic
  """
  @spec sub(GameServerId.t()) :: :ok
  def sub(game_server_id) do
    game_server_id |> topic() |> Endpoint.subscribe()
  end
end
