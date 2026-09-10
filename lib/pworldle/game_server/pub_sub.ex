defmodule Pworldle.GameServer.PubSub do
  @moduledoc false

  alias Pworldle.GameServer
  alias Pworldle.GameServerName
  alias PworldleWeb.Endpoint

  @doc """
  Create a topic for a given GameServerName
  """
  @spec topic(GameServerName.t()) :: String.t()
  def topic(game_server_name), do: "game_server:#{game_server_name}"

  @doc """
  Broadcast an event with a message for a GameServer's topic
  """
  @spec pub(GameServerName.t(), String.t(), term()) :: :ok | {:error, term()}
  def pub(game_server_name, event, msg) do
    game_server_name |> topic() |> Endpoint.broadcast(event, msg)
  end

  @doc """
  Broadcast an event with the GameServer struct as the message. Returns the unchanged GameServer struct.
  Useful in pipechains.
  """
  @spec pub_game_server(GameServer.t(), String.t()) :: GameServer.t()
  def pub_game_server(game_server, event) do
    game_server.name |> topic() |> Endpoint.broadcast(event, game_server)
    game_server
  end

  @doc """
  Subscribe to a GameServer's topic
  """
  @spec sub(GameServerName.t()) :: :ok
  def sub(game_server_name) do
    game_server_name |> topic() |> Endpoint.subscribe()
  end

  @spec unsub(GameServerName.t()) :: :ok
  def unsub(game_server_name) do
    game_server_name |> topic() |> Endpoint.unsubscribe()
  end
end
