defmodule Pworldle.GameRoom do
  @moduledoc false
  use GenServer

  alias __MODULE__.Player
  alias Pworldle.Countries
  alias Pworldle.Country
  alias Pworldle.GameRoomId

  defstruct [:id, answers: %{}, players: %{}, round: 0, results: %{}]

  @type round :: integer()
  @type players :: %{pid() => Player.t()}
  @type answers :: %{round() => Country.t()}
  @type results :: %{round() => Player.t()}

  @type t :: %__MODULE__{
          id: GameRoomId.t(),
          answers: answers(),
          players: players(),
          round: round(),
          results: results()
        }

  # API

  @doc """
  Spawns the GameRoom Genserver, linked to the calling process via start_link/3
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
  def join(room_id, player_name) do
    case Registry.lookup(Pworldle.GameRoomRegistry, room_id) do
      [{pid, _}] -> GenServer.call(pid, {:join_room, player_name})
      [] -> {:error, :room_not_found}
    end
  end

  @doc """
  Starts the game
  """
  def start_game, do: GenServer.call(self(), :start_game)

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
  def handle_call({:join_room, player_name}, from, game) do
  end

  def handle_call(:start_game, _from, game) do
  end
end
