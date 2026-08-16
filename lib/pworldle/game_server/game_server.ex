defmodule Pworldle.GameServer do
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
  alias Pworldle.GameServerId
  alias Pworldle.Guess
  alias Pworldle.Guesses

  defstruct [:id, answers: %{}, players: %{}, current_round: 0, round_winners: %{}]

  @type current_round :: integer()
  @type players :: %{pid() => Player.t()}
  @type answers :: %{current_round() => Country.t()}
  @type round_winners :: %{current_round() => Player.t()}

  @type t :: %__MODULE__{
          id: GameServerId.t(),
          answers: answers(),
          players: players(),
          current_round: current_round(),
          round_winners: round_winners()
        }

  @type join_error :: Player.error_reason() | :server_not_found | :game_already_started
  @type start_error :: :not_host | :game_already_started

  # API

  @doc """
  Spawns the GameServer Genserver, linked to the calling process via start_link/3.
  Generates a GameServerId and sends it back to the calling process as {:game_server_id, id}
  """
  @spec new(pid(), String.t(), integer()) :: Genserver.on_start()
  def new(host_pid, host_name, rounds \\ 5) do
    {:ok, server_id} = generate_server_id()

    GenServer.start_link(__MODULE__, %{server_id: server_id, rounds: rounds, host_pid: host_pid, host_name: host_name},
      name: {:via, Registry, {Pworldle.GameServerRegistry, server_id}}
    )
  end

  @doc """
  Adds a new player to the server.
  """
  @spec join(GameServerId.t(), String.t()) :: {:ok, players()} | {:error, join_error()}
  def join(server_id, player_name) do
    case Registry.lookup(Pworldle.GameServerRegistry, server_id) do
      [{pid, _}] -> GenServer.call(pid, {:join_server, player_name})
      [] -> {:error, :server_not_found}
    end
  end

  @doc """
  Starts the game after a 3 second countdown.
  """
  @spec start_game(game_server_pid :: pid(), player_pid :: pid()) :: :ok
  def start_game(game_server_pid, player_pid), do: GenServer.cast(game_server_pid, {:start, player_pid})

  @spec guess(pid(), Country.t(), integer()) :: {:ok, Guess.t()} | {:error, :already_answered}
  def guess(game_server_pid, country, client_round) do
    GenServer.call(game_server_pid, {:guess, country, client_round})
  end

  #######################
  # GenServer Callbacks #
  #######################

  @impl true
  def init(%{server_id: server_id, rounds: rounds, host_pid: host_pid, host_name: host_name}) do
    answers =
      Countries.list_countries()
      |> Enum.take_random(rounds)
      |> Enum.with_index(1)
      |> Map.new(fn {c, i} -> {i, c} end)

    host = Player.create_host(host_name, host_pid)
    send(host_pid, {:host_info, %{game_server_id: server_id, player: host}})

    {:ok, %__MODULE__{id: server_id, answers: answers, players: %{host_pid => host}}}
  end

  @impl true
  def handle_call({:join_server, player_name}, {from, _}, %__MODULE__{} = game_server)
      when game_server.current_round == 0 do
    case Player.create(player_name, from, game_server.players) do
      {:ok, player} ->
        game_server = Map.update!(game_server, :players, &Map.put(&1, player.pid, player))

        PubSub.pub(game_server.id, "player_joined", %{players: game_server.players})

        {:reply, {:ok, player}, game_server}

      error_reason ->
        {:reply, {:error, error_reason}, game_server}
    end
  end

  def handle_call({:join_server, _player_name}, _from, %__MODULE__{} = game_server),
    do: {:reply, {:error, :game_already_started}, game_server}

  def handle_call(
        {:guess, %Country{} = country, client_round},
        {from, _},
        %__MODULE__{current_round: current_round} = game_server
      )
      when client_round == current_round do
    guess = Guesses.create_guess(country, game_server.answers[current_round])
    player = game_server.players[from]

    if guess.correct? do
      game_server =
        game_server
        |> Map.update!(:round_winners, &Map.put(&1, current_round, player))
        |> Map.update!(:current_round, &(&1 + 1))

      PubSub.pub(game_server.id, "guess_correct", %{player: player, next_round: Round.new(game_server)})

      {:reply, {:ok, guess}, game_server}
    else
      {:reply, {:ok, guess}, game_server}
    end
  end

  def handle_call({:guess, %Country{}, client_round}, _from, %__MODULE__{current_round: current_round} = game_server)
      when client_round < current_round do
    {:reply, {:error, :already_answered}, game_server}
  end

  @impl true
  def handle_cast({:start, player_pid}, %__MODULE__{} = game_server) when game_server.current_round == 0 do
    if safe_get_in(game_server, [:players, player_pid, :role]) == :host do
      game_server = %{game_server | current_round: 1}
      first_round = Round.new(game_server)

      countdown(3, &PubSub.pub(game_server.id, "starting_in", %{starting_in: &1}), fn ->
        PubSub.pub(game_server.id, "start", %{round: first_round})
      end)

      {:noreply, game_server}
    else
      # in theory this shouldn't happen, but just in case let them know they did a bad thing
      send(player_pid, {:start_error, :not_host})
      {:noreply, game_server}
    end
  end

  def handle_cast({:start, player_pid}, %__MODULE__{} = game_server) when game_server.current_round != 0 do
    send(player_pid, {:start_error, :game_already_started})
    {:noreply, game_server}
  end

  defp generate_server_id do
    id = GameServerId.generate()

    case Registry.lookup(Pworldle.GameServerRegistry, id) do
      [] -> {:ok, id}
      [{_pid, _}] -> generate_server_id()
    end
  end
end
