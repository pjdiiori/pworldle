defmodule Pworldle.GameRoom do
  @moduledoc """
  A GenServer implementation for managing state and game flow for a multiplayer game of Pworldle.
  """
  use GenServer

  alias __MODULE__.Player
  alias __MODULE__.Round
  alias Pworldle.Countries
  alias Pworldle.Country
  alias Pworldle.GameRoomId

  defstruct [:id, answers: %{}, players: %{}, current_round: 0, results: %{}]

  @type current_round :: integer()
  @type players :: %{pid() => Player.t()}
  @type answers :: %{current_round() => Country.t()}
  @type results :: %{current_round() => Player.t()}

  @type t :: %__MODULE__{
          id: GameRoomId.t(),
          answers: answers(),
          players: players(),
          current_round: current_round(),
          results: results()
        }

  @type join_error :: Player.error_reason() | :room_not_found | :game_already_started
  @type start_error :: :not_host | :game_already_started

  # API

  @doc """
  Spawns the GameRoom Genserver, linked to the calling process via start_link/3.
  Generates a GameRoomId and sends it back to the calling process as {:game_room_id, id}
  """
  @spec new(pid(), String.t(), integer()) :: Genserver.on_start()
  def new(host_pid, host_name, rounds \\ 5) do
    {:ok, room_id} = generate_room_id()

    GenServer.start_link(__MODULE__, %{room_id: room_id, rounds: rounds, host_pid: host_pid, host_name: host_name},
      name: {:via, Registry, {Pworldle.GameRoomRegistry, room_id}}
    )
  end

  @doc """
  Adds a new player to the room.
  """
  @spec join(GameRoomId.t(), String.t()) :: {:ok, pid()} | {:error, join_error()}
  def join(room_id, player_name) do
    case Registry.lookup(Pworldle.GameRoomRegistry, room_id) do
      [{pid, _}] -> GenServer.call(pid, {:join_room, player_name})
      [] -> {:error, :room_not_found}
    end
  end

  @doc """
  Starts the game
  """
  @spec start_game(pid()) :: {:ok, Round.t()} | {:error, start_error()}
  # is this self() the pid of the genserver or the caller?
  def start_game(game_room_pid), do: GenServer.call(game_room_pid, :start_game)

  #######################
  # GenServer Callbacks #
  #######################

  @impl true
  def init(%{room_id: room_id, rounds: rounds, host_pid: host_pid, host_name: host_name}) do
    answers =
      Countries.list_countries()
      |> Enum.take_random(rounds)
      |> Enum.with_index(1)
      |> Map.new(fn {c, i} -> {i, c} end)

    host = Player.create_host(host_name, host_pid)
    send(host_pid, {:game_room_id, room_id})

    {:ok, %__MODULE__{id: room_id, answers: answers, players: %{host_pid => host}}}
  end

  defp generate_room_id do
    id = GameRoomId.generate()

    case Registry.lookup(Pworldle.GameRoomRegistry, id) do
      [] -> {:ok, id}
      [{_pid, _}] -> generate_room_id()
    end
  end

  @impl true
  def handle_call({:join_room, player_name}, {from, _}, game_room) when game_room.round == 0 do
    with {:ok, player} <- Player.create(player_name, from, game_room.players) do
      game_room = Map.update!(game_room, :players, &Map.put(&1, player.pid, player))
      # PubSub "a new player has joined"
      {:reply, {:ok, self()}, game_room}
    end
  end

  def handle_call({:join_room, _player_name}, _from, game_room), do: {:reply, {:error, :game_already_started}, game_room}

  def handle_call(:start_game, {from, _}, game_room) when game_room.current_round == 0 do
    if game_room.players[from].role == :host do
      current_round = 1
      game_room_round = %Round{number: current_round, country: game_room.answers[current_round]}
      # PubSub game started
      {:reply, {:ok, game_room_round}, %{game_room | current_round: current_round}}
    else
      {:reply, {:error, :not_host}, game_room}
    end
  end

  def handle_call(:start_game, _from, game_room), do: {:reply, {:error, :game_already_started}, game_room}
end
