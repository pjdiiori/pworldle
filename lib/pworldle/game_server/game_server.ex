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

  @type join_error :: %{field: atom(), message: String.t()}
  @type start_error :: :not_host | :game_already_started

  defstruct [:name, :answer, :total_rounds, current_round: 0, players: %{}, results: %{}, players_forfeit: []]

  @type round() :: integer()

  @type t :: %__MODULE__{
          name: GameServerName.t(),
          answer: Country.t(),
          total_rounds: integer(),
          current_round: round(),
          players: %{pid() => Player.t()},
          results: %{round() => %{winner: Player.t() | nil, answer: Country.t()}},
          # maybe make this a MapSet
          players_forfeit: list(pid())
        }

  @type internal_state :: {t(), answers :: %{round() => Country.t()}}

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
    case get_server_pid(server_name) do
      {:ok, pid} -> GenServer.call(pid, {:join_server, player_name})
      {:error, :server_not_found} -> {:error, %{field: :game_server_name, message: "game server not found"}}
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

  @spec reset_game(GameServerName.t(), integer()) :: :ok
  def reset_game(server_name, rounds) do
    server_name
    |> get_server_pid!()
    |> GenServer.call({:reset_game, rounds})
  end

  @spec guess(GameServerName.t(), Country.t(), integer()) :: {:ok, Guess.t()} | {:error, :already_answered}
  def guess(server_name, country, client_round) do
    server_name
    |> get_server_pid!()
    |> GenServer.call({:guess, country, client_round})
  end

  @spec give_up(GameServerName.t()) :: {:ok, :all_players_forfeit} | {:ok, :waiting_for_players}
  def give_up(server_name) do
    server_name
    |> get_server_pid!()
    |> GenServer.call(:give_up)
  end

  @spec shut_down(GameServerName.t()) :: :ok
  def shut_down(server_name) do
    server_name
    |> get_server_pid!()
    |> GenServer.stop()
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

  def get_server_pid!(server_name) do
    [{pid, _}] = Registry.lookup(Pworldle.GameServerRegistry, server_name)
    pid
  end

  defguard is_final_round(game_server)
           when is_struct(game_server, __MODULE__) and game_server.current_round == game_server.total_rounds

  #######################
  # GenServer Callbacks #
  #######################

  @impl true
  @spec init(map()) :: {:ok, internal_state()}
  def init(%{server_name: server_name, rounds: rounds, host_pid: host_pid, host_name: host_name}) do
    case Player.create_host(%{pid: host_pid, name: host_name}) do
      {:ok, host} ->
        answers = generate_game_answers(rounds)

        game_server = %__MODULE__{name: server_name, total_rounds: rounds, players: %{host_pid => host}}
        send(host_pid, {:server_started, game_server})

        {:ok, {game_server, answers}}

      {:error, changeset} ->
        {:error, handle_changeset_errors(changeset)}
    end
  end

  @impl true
  def handle_call({:join_server, player_name}, {from, _}, {%__MODULE__{} = game_server, answers})
      when game_server.current_round == 0 do
    case Player.create(%{name: player_name, pid: from}, game_server.players) do
      {:ok, player} ->
        game_server = Map.update!(game_server, :players, &Map.put(&1, player.pid, player))

        PubSub.pub(game_server.name, "player_joined", %{new_player: player, game_server: game_server})

        {:reply, {:ok, game_server}, {game_server, answers}}

      {:error, %Changeset{} = changeset} ->
        {:reply, handle_changeset_errors(changeset), {game_server, answers}}
    end
  end

  def handle_call({:join_server, _player_name}, _from, state),
    do: {:reply, {:error, %{field: :game_server_name, message: "that game already started"}}, state}

  def handle_call(
        {:guess, %Country{} = country, client_round},
        {from, _},
        {%__MODULE__{current_round: current_round} = game_server, answers}
      )
      when client_round == current_round do
    guess = Guesses.create_guess(country, game_server.answer)
    player = game_server.players[from]
    # check if game is over before advancing the round, so we don't PubSub game_over on penultimate round.
    final_round? = is_final_round(game_server)

    game_server =
      game_server
      |> maybe_update_results(player, guess)
      |> maybe_advance_round(answers, guess)
      |> maybe_broadcast_results(guess, final_round?)

    {:reply, {:ok, guess}, {game_server, answers}}
  end

  def handle_call(
        {:guess, %Country{}, client_round},
        _from,
        {%__MODULE__{current_round: current_round}, _answers} = state
      )
      when client_round < current_round do
    {:reply, {:error, :already_answered}, state}
  end

  # all players forfeit a round
  def handle_call(:give_up, _from, {%__MODULE__{} = game_server, answers})
      when length(game_server.players_forfeit) + 1 == map_size(game_server.players) do
    final_round? = is_final_round(game_server)

    game_server =
      if final_round? do
        game_server =
          game_server
          |> maybe_update_results(nil, nil)
          |> maybe_advance_round(answers, nil)

        PubSub.pub(game_server.name, "game_over", game_server)
        game_server
      else
        next_round = game_server.current_round + 1

        game_server =
          game_server
          |> Map.update!(
            :results,
            &Map.put(&1, game_server.current_round, %{winner: nil, answer: game_server.answer})
          )
          |> struct!(players_forfeit: [], answer: answers[next_round], current_round: next_round)

        PubSub.pub(game_server.name, "all_players_forfeit", game_server)
      end

    {:reply, {:ok, :all_players_forfeit}, {game_server, answers}}
  end

  def handle_call(:give_up, {from, _}, {%__MODULE__{} = game_server, answers}) do
    game_server = Map.update!(game_server, :players_forfeit, &[from | &1])
    PubSub.pub(game_server.name, "player_forfeit", %{game_server: game_server, player_pid: from})
    {:reply, {:ok, :waiting_for_players}, {game_server, answers}}
  end

  def handle_call({:reset_game, rounds}, _from, {%__MODULE__{} = game_server, _answers}) do
    answers = generate_game_answers(rounds)
    game_server = %{game_server | total_rounds: rounds, current_round: 0, results: %{}, players_forfeit: []}

    PubSub.pub(game_server.name, "game_server_reset", game_server)

    {:reply, :ok, {game_server, answers}}
  end

  defp generate_game_answers(rounds) do
    Countries.list_countries()
    |> Enum.take_random(rounds)
    |> Enum.with_index(1)
    |> Map.new(fn {answer, round} -> {round, answer} end)
  end

  @impl true
  def handle_cast({:start_game, player_pid}, {%__MODULE__{} = game_server, answers})
      when game_server.current_round == 0 do
    if player_is_host?(game_server, player_pid) do
      game_server = %{game_server | current_round: 1, answer: answers[1]}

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

  @impl true
  def terminate(_reason, {game_server, _answers}) do
    PubSub.pub(game_server.name, "server_shut_down", %{})
  end

  defp maybe_update_results(game_server, player, guess) when is_nil(guess) or guess.correct? do
    game_server
    |> Map.update!(
      :results,
      &Map.put(&1, game_server.current_round, %{winner: player, answer: game_server.answer})
    )
    |> struct!(players_forfeit: [])
  end

  defp maybe_update_results(game_server, _player, _guess), do: game_server

  defp maybe_advance_round(%__MODULE__{} = game_server, _answers, _guess) when is_final_round(game_server) do
    game_server
  end

  defp maybe_advance_round(%__MODULE__{} = game_server, answers, %Guess{correct?: true}) do
    next_round = game_server.current_round + 1

    %{game_server | current_round: next_round, answer: answers[next_round]}
  end

  defp maybe_advance_round(game_server, _answers, _guess), do: game_server

  defp maybe_broadcast_results(game_server, %Guess{correct?: true}, final_round?) do
    PubSub.pub(game_server.name, "guess_correct", game_server)

    if final_round? do
      # after delay?
      PubSub.pub(game_server.name, "game_over", game_server)
    end

    game_server
  end

  defp maybe_broadcast_results(game_server, _guess, _final_round?), do: game_server

  defp generate_server_name do
    name = GameServerName.generate()

    case Registry.lookup(Pworldle.GameServerRegistry, name) do
      [] -> {:ok, name}
      [{_pid, _}] -> generate_server_name()
    end
  end

  # this pattern sucks
  defp handle_changeset_errors(changeset) do
    case Changeset.traverse_errors(changeset, &elem(&1, 0)) do
      %{name: [message]} -> %{field: :player_name, message: message}
      _ -> :error
    end
  end
end
