defmodule Pworldle.GameRoom.PubSub do
  @moduledoc false

  alias Pworldle.GameRoomId
  alias PworldleWeb.Endpoint

  @doc """
  Create a topic for a given GameRoomId
  """
  @spec topic(GameRoomId.t()) :: String.t()
  def topic(game_room_id), do: "game_room:#{game_room_id}"

  @doc """
  Broadcast an event with a message for a GameRoom's topic
  """
  @spec pub(GameRoomId.t(), String.t(), term()) :: :ok | {:error, term()}
  def pub(game_room_id, event, msg) do
    game_room_id |> topic() |> Endpoint.broadcast(event, msg)
  end

  @doc """
  Subscribe to a GameRoom's topic
  """
  @spec sub(GameRoomId.t()) :: :ok
  def sub(game_room_id) do
    game_room_id |> topic() |> Endpoint.subscribe()
  end
end
