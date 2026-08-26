defmodule Pworldle.GameServer do
  @moduledoc """
  A GenServer implementation for managing state and game flow for a multiplayer game of Pworldle.
  """
  use GenServer

  import Pworldle.Helpers

  alias __MODULE__.Player
  alias __MODULE__.PubSub
  alias Ecto.Changeset
  alias Pworldle.Countries
  alias Pworldle.Country
  alias Pworldle.GameServerName
  alias Pworldle.Guess
  alias Pworldle.Guesses

  @type join_error :: Player.error_reason() | :server_not_found | :game_already_started
  @type start_error :: :not_host | :game_already_started

  defstruct [:name, :answer, :total_rounds, current_round: 0, players: %{}, results: %{}]

  @type round() :: integer()

  @type t :: %__MODULE__{
          name: GameServerName.t(),
          answer: Country.t(),
          total_rounds: integer(),
          current_round: round(),
          players: %{pid() => Player.t()},
          results: %{round() => %{winner: Player.t(), answer: Country.t()}}
        }

  @type internal_state :: {t(), answers :: [Country.t()]}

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
  @spec join(GameServerName.t(), String.t()) :: {:ok, t()} | {:error, join_error()}
  def join(server_name, player_name) do
    with {:ok, pid} <- get_server_pid(server_name) do
      GenServer.call(pid, {:join_server, player_name})
    end
  end

  @doc """
  Leave the game
  """
  @spec leave(GameServerName.t(), pid()) :: :ok
  def leave(server_name, player_pid) do
    server_name
    |> get_server_pid!()
    |> GenServer.cast({:leave_server, player_pid})
  end

  @doc """
  Starts the game after a 3 second countdown.
  """
  @spec start_game(GameServerName.t(), player_pid :: pid()) :: :ok
  def start_game(server_name, player_pid) do
    server_name
    |> get_server_pid!()
    |> GenServer.cast({:start_game, player_pid})
  end

  @spec guess(GameServerName.t(), Country.t(), integer()) :: {:ok, Guess.t()} | {:error, :already_answered}
  def guess(server_name, country, client_round) do
    server_name
    |> get_server_pid!()
    |> GenServer.call({:guess, country, client_round})
  end

  def start_changeset(attrs) do
    types = %{player_name: :string, rounds: :integer}

    {%{rounds: 10}, types}
    |> Changeset.cast(attrs, Map.keys(types))
    |> Changeset.validate_required([:player_name])
  end

  def start_form(attrs_or_changeset \\ %{})
  def start_form(%Changeset{} = changeset), do: Phoenix.Component.to_form(changeset, as: :start_server)
  def start_form(attrs), do: attrs |> start_changeset() |> start_form()

  def join_form(attrs_or_changeset \\ %{})
  def join_form(%Changeset{} = changeset), do: Phoenix.Component.to_form(changeset, as: :join_server)
  def join_form(attrs), do: attrs |> join_changeset() |> join_form()

  def join_changeset(attrs) do
    types = %{player_name: :string, game_server_name: :string}
    fields = Map.keys(types)

    {%{}, types}
    |> Changeset.cast(attrs, fields)
    |> Changeset.validate_required(fields)
  end

  @spec player_is_host?(t(), pid()) :: boolean()
  def player_is_host?(%__MODULE__{} = game_server, pid), do: game_server.players[pid].role == :host
  def player_is_host?(_game_server, _pid), do: false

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
  @spec init(map()) :: {:ok, internal_state()}
  def init(%{server_name: server_name, rounds: rounds, host_pid: host_pid, host_name: host_name}) do
    answers = Enum.take_random(Countries.list_countries(), rounds)
    host = Player.create_host(host_name, host_pid)
    game_server = %__MODULE__{name: server_name, total_rounds: rounds, players: %{host_pid => host}}
    send(host_pid, {:server_started, game_server})

    {:ok, {game_server, answers}}
  end

  @impl true
  def handle_call({:join_server, player_name}, {from, _}, {%__MODULE__{} = game_server, answers})
      when game_server.current_round == 0 do
    case Player.create(player_name, from, game_server.players) do
      {:ok, player} ->
        players = Map.put(game_server.players, player.pid, player)
        game_server = %{game_server | players: players}

        PubSub.pub(game_server.name, "player_joined", %{new_player: player, game_server: game_server})

        {:reply, {:ok, game_server}, {game_server, answers}}

      error ->
        {:reply, error, {game_server, answers}}
    end
  end

  def handle_call({:join_server, _player_name}, _from, state), do: {:reply, {:error, :game_already_started}, state}

  def handle_call(
        {:guess, %Country{} = country, client_round},
        {from, _},
        {%__MODULE__{current_round: current_round} = game_server, answers}
      )
      when client_round == current_round do
    guess = Guesses.create_guess(country, game_server.answer)
    player = game_server.players[from]
    next_round = current_round + 1

    if guess.correct? do
      game_server =
        game_server
        |> Map.update!(:results, &Map.put(&1, current_round, %{winner: player, answer: game_server.answer}))
        |> struct!(current_round: next_round, answer: Enum.at(answers, next_round))

      PubSub.pub(game_server.name, "guess_correct", game_server)

      {:reply, {:ok, guess}, {game_server, answers}}
    else
      {:reply, {:ok, guess}, {game_server, answers}}
    end
  end

  def handle_call(
        {:guess, %Country{}, client_round},
        _from,
        {%__MODULE__{current_round: current_round}, _answers} = state
      )
      when client_round < current_round do
    {:reply, {:error, :already_answered}, state}
  end

  @impl true
  def handle_cast({:start_game, player_pid}, {%__MODULE__{} = game_server, answers})
      when game_server.current_round == 0 do
    if player_is_host?(game_server, player_pid) do
      game_server = %{game_server | current_round: 1, answer: Enum.at(answers, 1)}

      countdown(
        3,
        &PubSub.pub(game_server.name, "game_starting_in", %{starting_in: &1}),
        fn -> PubSub.pub(game_server.name, "game_start", game_server) end
      )

      {:noreply, {game_server, answers}}
    else
      # in theory this shouldn't happen, but just in case let them know they did a bad thing
      send(player_pid, {:start_error, :not_host})
      {:noreply, {game_server, answers}}
    end
  end

  def handle_cast({:start_game, player_pid}, {%__MODULE__{current_round: current_round}, _answers} = state)
      when current_round != 0 do
    send(player_pid, {:start_error, :game_already_started})
    {:noreply, state}
  end

  def handle_cast({:leave_server, player_pid}, {%__MODULE__{} = game_server, answers}) do
    player = game_server.players[player_pid]
    game_server = Map.update!(game_server, :players, &Map.delete(&1, player_pid))
    PubSub.pub(game_server.name, "player_left", %{player_left: player, game_server: game_server})

    {:noreply, {game_server, answers}}
  end

  defp generate_server_name do
    name = GameServerName.generate()

    case Registry.lookup(Pworldle.GameServerRegistry, name) do
      [] -> {:ok, name}
      [{_pid, _}] -> generate_server_name()
    end
  end
end
