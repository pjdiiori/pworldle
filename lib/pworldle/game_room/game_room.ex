defmodule Pworldle.GameRoom do
  @moduledoc """
  A GenServer implementation for managing state and game flow for a multiplayer game of Pworldle.
  """
  use GenServer

  import Pworldle.Helpers

  alias __MODULE__.Player
  alias __MODULE__.PubSub
  alias __MODULE__.Round
  alias Pworldle.Countries
  alias Pworldle.Country
  alias Pworldle.GameRoomId
  alias Pworldle.Guess
  alias Pworldle.Guesses

  defstruct [:id, answers: %{}, players: %{}, current_round: 0, round_winners: %{}]

  @type current_round :: integer()
  @type players :: %{pid() => Player.t()}
  @type answers :: %{current_round() => Country.t()}
  @type round_winners :: %{current_round() => Player.t()}

  @type t :: %__MODULE__{
          id: GameRoomId.t(),
          answers: answers(),
          players: players(),
          current_round: current_round(),
          round_winners: round_winners()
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
  @spec join(GameRoomId.t(), String.t()) :: {:ok, players()} | {:error, join_error()}
  def join(room_id, player_name) do
    case Registry.lookup(Pworldle.GameRoomRegistry, room_id) do
      [{pid, _}] -> GenServer.call(pid, {:join_room, player_name})
      [] -> {:error, :room_not_found}
    end
  end

  @doc """
  Starts the game after a 3 second countdown.
  """
  @spec start_game(game_room_pid :: pid(), player_pid :: pid()) :: :ok
  def start_game(game_room_pid, player_pid), do: GenServer.cast(game_room_pid, {:start, player_pid})

  @spec guess(pid(), Country.t(), integer()) :: {:ok, Guess.t()} | {:error, :already_answered}
  def guess(game_room_pid, country, client_round) do
    GenServer.call(game_room_pid, {:guess, country, client_round})
  end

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
    send(host_pid, {:host_info, %{game_room_id: room_id, player: host}})

    {:ok, %__MODULE__{id: room_id, answers: answers, players: %{host_pid => host}}}
  end

  @impl true
  def handle_call({:join_room, player_name}, {from, _}, %__MODULE__{} = game_room) when game_room.current_round == 0 do
    case Player.create(player_name, from, game_room.players) do
      {:ok, player} ->
        game_room = Map.update!(game_room, :players, &Map.put(&1, player.pid, player))

        PubSub.pub(game_room.id, "player_joined", %{players: game_room.players})

        {:reply, {:ok, player}, game_room}

      error_reason ->
        {:reply, {:error, error_reason}, game_room}
    end
  end

  def handle_call({:join_room, _player_name}, _from, %__MODULE__{} = game_room),
    do: {:reply, {:error, :game_already_started}, game_room}

  def handle_call(
        {:guess, %Country{} = country, client_round},
        {from, _},
        %__MODULE__{current_round: current_round} = game_room
      )
      when client_round == current_round do
    guess = Guesses.create_guess(country, game_room.answers[current_round])
    player = game_room.players[from]

    if guess.correct? do
      game_room =
        game_room
        |> Map.update!(:round_winners, &Map.put(&1, current_round, player))
        |> Map.update!(:current_round, &(&1 + 1))

      PubSub.pub(game_room.id, "guess_correct", %{player: player, next_round: Round.new(game_room)})

      {:reply, {:ok, guess}, game_room}
    else
      {:reply, {:ok, guess}, game_room}
    end
  end

  def handle_call({:guess, %Country{}, client_round}, _from, %__MODULE__{current_round: current_round} = game_room)
      when client_round < current_round do
    {:reply, {:error, :already_answered}, game_room}
  end

  @impl true
  def handle_cast({:start, player_pid}, %__MODULE__{} = game_room) when game_room.current_round == 0 do
    if safe_get_in(game_room, [:players, player_pid, :role]) == :host do
      game_room = %{game_room | current_round: 1}
      first_round = Round.new(game_room)

      countdown(3, &PubSub.pub(game_room.id, "starting_in", %{starting_in: &1}), fn ->
        PubSub.pub(game_room.id, "start", %{round: first_round})
      end)

      {:noreply, game_room}
    else
      # in theory this shouldn't happen, but just in case let them know they did a bad thing
      send(player_pid, {:start_error, :not_host})
      {:noreply, game_room}
    end
  end

  def handle_cast({:start, player_pid}, %__MODULE__{} = game_room) when game_room.current_round != 0 do
    send(player_pid, {:start_error, :game_already_started})
    {:noreply, game_room}
  end

  defp generate_room_id do
    id = GameRoomId.generate()

    case Registry.lookup(Pworldle.GameRoomRegistry, id) do
      [] -> {:ok, id}
      [{_pid, _}] -> generate_room_id()
    end
  end
end
