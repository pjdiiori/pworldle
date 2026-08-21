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
  alias Pworldle.GameServerName
  alias Pworldle.Guess
  alias Pworldle.Guesses

  defstruct [:name, answers: %{}, players: %{}, current_round: 0, round_winners: %{}]

  @type current_round :: integer()
  @type players :: %{pid() => Player.t()}
  @type answers :: %{current_round() => Country.t()}
  @type round_winners :: %{current_round() => Player.t()}

  @type t :: %__MODULE__{
          name: GameServerName.t(),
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
  Generates a GameServerName and sends it back to the calling process as {:game_server_name, name}
  """
  @spec new(pid(), String.t(), integer()) :: Genserver.on_start()
  def new(host_pid, host_name, rounds \\ 5) do
    {:ok, server_name} = generate_server_name()

    GenServer.start_link(
      __MODULE__,
      %{server_name: server_name, rounds: rounds, host_pid: host_pid, host_name: host_name},
      name: {:via, Registry, {Pworldle.GameServerRegistry, server_name}}
    )
  end

  @doc """
  Adds a new player to the server.
  """
  @spec join(GameServerName.t(), String.t()) :: {:ok, %{players: players(), rounds: integer()}} | {:error, join_error()}
  def join(server_name, player_name) do
    with {:ok, pid} <- get_server_pid(server_name) do
      GenServer.call(pid, {:join_server, player_name})
    end
  end

  @doc """
  Starts the game after a 3 second countdown.
  """
  @spec start_game(GameServerName.t(), player_pid :: pid()) :: :ok
  def start_game(server_name, player_pid) do
    server_name
    |> get_server_pid!()
    |> GenServer.cast({:start, player_pid})
  end

  @spec guess(GameServerName.t(), Country.t(), integer()) :: {:ok, Guess.t()} | {:error, :already_answered}
  def guess(server_name, country, client_round) do
    server_name
    |> get_server_pid!()
    |> GenServer.call({:guess, country, client_round})
  end

  defp get_server_pid(server_name) do
    case Registry.lookup(Pworldle.GameServerRegistry, server_name) do
      [{pid, _}] -> {:ok, pid}
      _ -> {:error, :server_not_found}
    end
  end

  defp get_server_pid!(server_name) do
    [{pid, _}] = Registry.lookup(Pworldle.GameServerRegistry, server_name)
    pid
  end

  #######################
  # GenServer Callbacks #
  #######################

  @impl true
  def init(%{server_name: server_name, rounds: rounds, host_pid: host_pid, host_name: host_name}) do
    answers =
      Countries.list_countries()
      |> Enum.take_random(rounds)
      |> Enum.with_index(1)
      |> Map.new(fn {c, i} -> {i, c} end)

    host = Player.create_host(host_name, host_pid)
    send(host_pid, {:server_started, %{game_server_name: server_name, player: host}})

    {:ok, %__MODULE__{name: server_name, answers: answers, players: %{host_pid => host}}}
  end

  @impl true
  def handle_call({:join_server, player_name}, {from, _}, %__MODULE__{} = game_server)
      when game_server.current_round == 0 do
    case Player.create(player_name, from, game_server.players) do
      {:ok, player} ->
        game_server = Map.update!(game_server, :players, &Map.put(&1, player.pid, player))

        PubSub.pub(game_server.name, "player_joined", %{new_player: player, players: game_server.players})

        {:reply, {:ok, %{players: game_server.players, rounds: map_size(game_server.answers)}}, game_server}

      error ->
        {:reply, error, game_server}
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

      PubSub.pub(game_server.name, "guess_correct", %{player: player, next_round: Round.new(game_server)})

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

      countdown(
        3,
        &PubSub.pub(game_server.name, "starting_in", %{starting_in: &1}),
        fn -> PubSub.pub(game_server.name, "start", %{round: first_round}) end
      )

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

  defp generate_server_name do
    name = GameServerName.generate()

    case Registry.lookup(Pworldle.GameServerRegistry, name) do
      [] -> {:ok, name}
      [{_pid, _}] -> generate_server_name()
    end
  end
end
