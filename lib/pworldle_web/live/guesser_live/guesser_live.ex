defmodule PworldleWeb.GuesserLive do
  @moduledoc false
  use PworldleWeb, :live_view

  import __MODULE__.GameServerComponents
  import LiveSelect

  alias Ecto.Changeset
  alias Phoenix.HTML.Form
  alias Phoenix.Socket.Broadcast
  alias Pworldle.Countries
  alias Pworldle.Country
  alias Pworldle.GameServer
  alias Pworldle.GameServer.Player
  alias Pworldle.GameServer.PubSub
  alias Pworldle.Guess
  alias Pworldle.Guesses

  @impl true
  def mount(_params, _session, socket) do
    # game_server = mock_game_server()

    {:ok,
     socket
     |> assign(:reveal, false)
     |> assign(:made_selection, false)
     |> assign(:country, Countries.get_random())
     |> assign(:country_options, country_options())
     |> assign(:form, guess_form())
     |> assign(:guess, %Guess{})
     |> assign(:guesses, [])
     |> assign(:start_game_server_form, start_form())
     |> assign(:join_game_server_form, join_form())
     |> assign(:game_server, nil)
     |> assign(:game_server_loading, false)
     |> assign(:game_over, false)
     |> assign(:winners, nil)}
  end

  @impl true
  def handle_event("dismiss", _, socket), do: {:noreply, dismiss(socket)}

  def handle_event("reveal", _, %{assigns: %{game_server: %GameServer{} = game_server}} = socket) do
    waiting? =
      case GameServer.give_up(game_server.name) do
        {:ok, :waiting_for_players} -> true
        {:ok, :all_players_forfeit} -> false
      end

    {:noreply,
     socket
     |> assign(reveal: true)
     |> LiveToast.put_toast(
       :error,
       "The answer was #{game_server.answer.name}.#{if waiting?, do: "\nWaiting for remaining players to get it or forfeit."}",
       duration: 3000
     )}
  end

  def handle_event("reveal", _, socket), do: {:noreply, assign(socket, reveal: true)}

  def handle_event("live_select_change", %{"text" => search_text, "id" => id}, socket) do
    search_results = search_countries(socket.assigns.country_options, search_text)

    send_update(LiveSelect.Component, id: id, options: search_results)

    {:noreply,
     socket
     |> assign(:form, guess_form(%{"country" => search_text}))
     |> assign(:live_select_options, search_results)}
  end

  def handle_event("select-country", %{"guess" => attrs}, socket) do
    {:noreply,
     socket
     |> assign(:form, guess_form(attrs))
     |> assign(:made_selection, true)
     |> push_event("focus-element", %{"id" => "guess-button"})}
  end

  # GameServer guess
  def handle_event("submit-guess", %{"guess" => attrs}, %{assigns: %{game_server: %GameServer{} = game_server}} = socket) do
    changeset = guess_changeset(attrs)

    with {:ok, %{country: country}} <- Changeset.apply_action(changeset, :submit),
         %Country{} = guessed_country <- find_guessed_country(country),
         {:ok, %Guess{} = guess} <- GameServer.guess(game_server.name, guessed_country, game_server.current_round) do
      if guess in socket.assigns.guesses do
        {:error, changeset} =
          changeset
          |> Changeset.add_error(:country, "already guessed!")
          |> Changeset.apply_action(:guess)

        {:noreply, assign(socket, :form, guess_form(changeset))}
      else
        {:noreply,
         socket
         |> assign(:form, guess_form(%{"country" => ""}))
         |> assign(:guess, guess)
         |> update(:guesses, &[guess | &1])
         |> assign(:made_selection, false)
         |> push_event("focus-element", %{"id" => "guess_country_text_input"})}
      end
    else
      _ ->
        {:noreply, LiveToast.put_toast(socket, :error, "Something went wrong.", duration: 3000)}
    end
  end

  # Regular guess
  def handle_event("submit-guess", %{"guess" => attrs}, socket) do
    %{guesses: guesses, country: country} = socket.assigns
    changeset = guess_changeset(attrs)

    case find_guessed_country(attrs["country"]) do
      nil ->
        {:noreply, socket}

      guessed_country ->
        guess = Guesses.create_guess(guessed_country, country)

        if guess in guesses do
          {:error, changeset} =
            changeset
            |> Changeset.add_error(:country, "already guessed!")
            |> Changeset.apply_action(:guess)

          {:noreply, assign(socket, :form, guess_form(changeset))}
        else
          socket =
            socket
            |> assign(:form, guess_form(%{"country" => ""}))
            |> assign(:guess, guess)
            |> assign(:guesses, [guess | guesses])
            |> assign(:reveal, length(guesses) == 5)
            |> assign(:made_selection, false)
            |> push_event("focus-element", %{"id" => "guess_country_text_input"})
            |> then(&if(guess.correct?, do: push_event(&1, "confetti", %{}), else: &1))

          {:noreply, socket}
        end
    end
  end

  def handle_event("change-game-server-settings", %{"join_server" => attrs}, socket) do
    {:noreply, assign(socket, :join_game_server_form, join_form(attrs))}
  end

  def handle_event("join-game-server", %{"join_server" => attrs}, socket) do
    changeset = join_changeset(attrs)

    socket =
      with {:ok, %{player_name: player_name, game_server_name: server_name}} <- Changeset.apply_action(changeset, :submit),
           {:ok, %GameServer{} = game_server} <- GameServer.join(server_name, player_name) do
        PubSub.sub(game_server.name)

        socket
        |> assign(:guesses, [])
        |> assign(:game_server, game_server)
      else
        {:error, %Changeset{} = changeset} ->
          assign(socket, :join_game_server_form, join_form(changeset))

        # this pattern sucks
        {:error, %{field: field, message: message}} ->
          {:error, changeset} =
            changeset
            |> Changeset.add_error(field, message)
            |> Changeset.apply_action(:validate)

          assign(socket, :join_game_server_form, join_form(changeset))

        _error ->
          LiveToast.put_toast(socket, :error, "Something went wrong!", duration: 3000)
      end

    {:noreply, socket}
  end

  def handle_event("change-game-server-settings", %{"start_server" => attrs}, socket) do
    {:noreply, assign(socket, :start_game_server_form, start_form(attrs))}
  end

  def handle_event("new-game-server", %{"start_server" => attrs}, socket) do
    changeset = start_changeset(attrs)

    socket =
      with {:ok, %{player_name: player_name, rounds: rounds}} <- Changeset.apply_action(changeset, :submit),
           {:ok, _game_server_pid} <- GameServer.new(self(), player_name, rounds) do
        socket
        |> assign(:game_server_loading, true)
        |> assign(:guesses, [])
      else
        {:error, %Changeset{} = changeset} ->
          assign(socket, :start_game_server_form, start_form(changeset))

        {:error, %{field: field, message: message}} ->
          {:error, changeset} =
            changeset
            |> Changeset.add_error(field, message)
            |> Changeset.apply_action(:validate)

          assign(socket, :start_game_server_form, start_form(changeset))

        _error ->
          LiveToast.put_toast(socket, :error, "Uh oh, an error occurred starting the server.", duration: 3000)
      end

    {:noreply, socket}
  end

  def handle_event("start-game", _, socket) do
    GameServer.start_game(socket.assigns.game_server.name, self())
    {:noreply, assign(socket, :game_server_loading, true)}
  end

  def handle_event("change-reset-game", %{"start_server" => attrs}, socket) do
    {:noreply, assign(socket, :start_game_server_form, start_form(attrs))}
  end

  def handle_event("reset-game", %{"start_server" => attrs}, socket) do
    changeset =
      attrs |> Map.put("player_name", socket.assigns.game_server.players[self()].name) |> start_changeset()

    case Changeset.apply_action(changeset, :validate) do
      {:ok, %{rounds: rounds}} ->
        GameServer.reset_game(socket.assigns.game_server.name, rounds)
        {:noreply, socket}

      {:error, changeset} ->
        {:noreply, assign(socket, :start_game_server_form, start_form(changeset))}
    end
  end

  def handle_event("leave-server", _, socket) do
    game_server_name = socket.assigns.game_server.name

    :ok = PubSub.unsub(game_server_name)
    :ok = GameServer.leave(game_server_name, self())
    {:noreply, socket |> assign(:game_server, nil) |> LiveToast.put_toast(:info, "You left the server", duration: 3000)}
  end

  def handle_event("shut-down-server", _, socket) do
    game_server_name = socket.assigns.game_server.name

    :ok = PubSub.unsub(game_server_name)
    :ok = GameServer.shut_down(game_server_name)

    {:noreply,
     socket
     |> assign(:game_server, nil)
     |> assign(:game_over, false)
     |> dismiss()
     |> LiveToast.put_toast(:info, "Server shut down", duration: 3000)}
  end

  @impl true
  def handle_info({:server_started, %GameServer{} = game_server}, socket) do
    :timer.sleep(1500)
    PubSub.sub(game_server.name)

    {:noreply,
     socket
     |> assign(:game_server, game_server)
     |> assign(:game_server_loading, false)}
  end

  # PubSub
  def handle_info(
        %Broadcast{event: "player_joined", payload: %{new_player: new_player, game_server: game_server}},
        socket
      ) do
    {:noreply,
     socket
     |> assign(:game_server, game_server)
     |> LiveToast.put_toast(:info, "#{new_player.name} just joined the server", duration: 3000)}
  end

  def handle_info(%Broadcast{event: "game_starting_in", payload: %{starting_in: starting_in}}, socket) do
    {:noreply,
     socket
     |> clear_flash()
     |> assign(:starting_in, starting_in)
     |> assign(:game_server_loading, true)}
  end

  def handle_info(%Broadcast{event: "game_start", payload: %GameServer{} = game_server}, socket) do
    {:noreply,
     socket
     |> clear_flash()
     |> assign(:game_server, game_server)
     |> assign(:game_server_loading, false)}
  end

  def handle_info(%Broadcast{event: "guess_correct", payload: %GameServer{} = game_server}, socket) do
    previous_round = socket.assigns.game_server.current_round
    %{winner: player, answer: answer} = game_server.results[previous_round]

    {flash_kind, player_name} = if player.pid == self(), do: {:info, "You"}, else: {:error, player.name}

    {:noreply,
     socket
     |> dismiss()
     |> assign(:game_server, game_server)
     |> clear_flash()
     |> LiveToast.put_toast(flash_kind, "#{player_name} got it! The answer was #{answer.name}", duration: 3000)}
  end

  def handle_info(
        %Broadcast{event: "player_forfeit", payload: %{game_server: game_server, player_pid: player_pid}},
        socket
      ) do
    player = game_server.players[player_pid]

    {:noreply,
     socket
     |> assign(:game_server, game_server)
     |> then(
       &if(player_pid == self(),
         do: &1,
         else: LiveToast.put_toast(&1, :error, "#{player.name} gave up!", duration: 3000)
       )
     )}
  end

  def handle_info(%Broadcast{event: "all_players_forfeit", payload: %GameServer{} = game_server}, socket) do
    {:noreply,
     socket
     |> dismiss()
     |> assign(:game_server, game_server)
     |> LiveToast.put_toast(:error, "Everyone gave up! ...Moving on then", duration: 3000)}
  end

  def handle_info(%Broadcast{event: "game_over", payload: %GameServer{} = game_server}, socket) do
    winners = determine_winners(game_server)
    i_won? = self() in Enum.map(winners, & &1.pid)

    {:noreply,
     socket
     |> assign(game_over: true, game_server: game_server, winners: winners)
     |> clear_flash()
     |> push_event("exec_js", %{to: "#game-over-modal", js: show_modal("game-over-modal")})
     |> then(&if(i_won?, do: push_event(&1, "confetti", %{}), else: &1))}
  end

  def handle_info(%Broadcast{event: "game_server_reset", payload: %GameServer{} = game_server}, socket) do
    {:noreply, socket |> assign(:game_server, game_server) |> assign(:game_over, false) |> assign(:winners, nil)}
  end

  def handle_info(%Broadcast{event: "player_left", payload: %{player_left: player, game_server: game_server}}, socket) do
    {:noreply,
     socket
     |> assign(:game_server, game_server)
     |> LiveToast.put_toast(:error, "#{player.name} left", duration: 3000)}
  end

  def handle_info(%Broadcast{event: "server_shut_down"}, socket) do
    {:noreply,
     socket
     |> assign(:game_server, nil)
     |> assign(:game_over, false)
     |> dismiss()
     |> LiveToast.put_toast(:error, "The host shut the server down. Game Over!", duration: 3000)}
  end

  @impl true
  def terminate(_reason, %{assigns: %{game_server: %GameServer{} = game_server}}) do
    if GameServer.player_is_host?(game_server, self()) do
      :ok
    else
      GameServer.leave(game_server.name, self())
    end
  end

  def terminate(_reason, _socket), do: :ok

  defp guess_form(attrs_or_changeset \\ %{})
  defp guess_form(%Changeset{} = changeset), do: to_form(changeset, as: :guess)
  defp guess_form(attrs), do: attrs |> guess_changeset() |> guess_form()

  defp start_form(attrs_or_changeset \\ %{})
  defp start_form(%Changeset{} = changeset), do: Phoenix.Component.to_form(changeset, as: :start_server)
  defp start_form(attrs), do: attrs |> start_changeset() |> start_form()

  defp join_form(attrs_or_changeset \\ %{})
  defp join_form(%Changeset{} = changeset), do: Phoenix.Component.to_form(changeset, as: :join_server)
  defp join_form(attrs), do: attrs |> join_changeset() |> join_form()

  defp guess_changeset(attrs) do
    Changeset.cast({%{}, %{country: :string}}, attrs, [:country])
  end

  defp start_changeset(attrs) do
    types = %{player_name: :string, rounds: :integer}

    {%{rounds: 10}, types}
    |> Changeset.cast(attrs, Map.keys(types))
    |> Changeset.validate_required(Map.keys(types))
    |> Changeset.validate_number(:rounds, less_than: 21, greater_than: 0)
  end

  defp join_changeset(attrs) do
    types = %{player_name: :string, game_server_name: :string}
    fields = Map.keys(types)

    {%{}, types}
    |> Changeset.cast(attrs, fields)
    |> Changeset.validate_required(fields)
  end

  defp dismiss(socket) do
    socket
    |> assign(:reveal, false)
    |> assign(:country, Countries.get_random())
    |> assign(:guess, %Guess{})
    |> assign(:guesses, [])
  end

  def image_path(country) do
    filename = "#{Countries.hash_country_code(country)}.svg"

    static_path(PworldleWeb.Endpoint, ~p"/images/countries/#{filename}")
  end

  defp pick_emoji(bearing, correct?) do
    if correct? do
      "#{Exmoji.from_short_name("tada")}"
    else
      "#{bearing.emoji}"
    end
  end

  defp find_guessed_country(guessed_country_name) do
    Enum.find(Countries.list_countries(), &(normalize_string(&1.name) == normalize_string(guessed_country_name)))
  end

  defp search_countries(country_options, search_text) do
    normalized_search = normalize_string(search_text)
    contains = &(normalize_string(&1) =~ normalized_search)
    jaro = fn n -> n |> normalize_string() |> String.jaro_distance(normalized_search) >= 0.75 end

    country_options
    |> Enum.reduce_while([], fn %{value: name, label: label} = option, acc ->
      cond do
        normalized_search == normalize_string(name) -> {:halt, [option]}
        normalized_search == normalize_string(label) -> {:halt, [option]}
        contains.(name) || contains.(label) || jaro.(name) || jaro.(label) -> {:cont, [option | acc]}
        true -> {:cont, acc}
      end
    end)
    |> Enum.reverse()
  end

  defp normalize_string(string) do
    string
    |> String.downcase()
    |> String.normalize(:nfd)
    |> String.replace(~r/\p{Mn}/u, "")
  end

  defp country_options do
    Enum.map(Countries.list_countries(), fn
      %{name: "Andorra"} -> %{label: "Andorra", value: "Andorra"}
      %{name: "Côte d'Ivoire"} -> %{label: "Ivory Coast", value: "Côte d'Ivoire"}
      %{name: name, aliases: [common_name | _rest]} -> %{label: common_name, value: name}
    end)
  end

  @spec determine_winners(GameServer.t()) :: [Player.t()]
  defp determine_winners(game_server) do
    [{_rank, players} | _] = rank_players(game_server)

    players
  end

  defp winners_text([winner]), do: "#{player_name(winner)} won!"
  defp winners_text([_ | _] = winners), do: map_join_oxford_comma(winners, &player_name/1) <> " tied for first!"
  defp winners_text(_winners), do: ""

  defp player_name(player), do: if(player.pid == self(), do: "You", else: player.name)

  defp map_join_oxford_comma([item], mapper), do: mapper.(item)
  defp map_join_oxford_comma([_, _] = list, mapper), do: Enum.map_join(list, " and ", mapper)

  defp map_join_oxford_comma(list, mapper) do
    {last, list} = List.pop_at(list, -1)
    Enum.map_join(list, ", ", mapper) <> " and #{mapper.(last)}"
  end

  defp show_give_up_button(_game_server, true = _game_over), do: false
  defp show_give_up_button(%GameServer{current_round: 0}, _game_over), do: false
  defp show_give_up_button(%GameServer{current_round: current_round}, _game_over) when current_round > 0, do: true
  defp show_give_up_button(_game_server, _game_over), do: true

  attr :country, Country, required: true
  attr :game_server, GameServer
  attr :loading, :boolean, default: false
  attr :starting_in, :string
  attr :game_over, :boolean
  attr :start_form, Form

  defp country_image(%{game_server: %GameServer{} = game_server, game_over: true} = assigns) do
    assigns = assign(assigns, :is_host?, GameServer.player_is_host?(game_server, self()))

    ~H"""
    <div class="flex flex-col gap-4 items-center mb-8 font-mono">
      <.globeule class="size-60" animate />
      <p class="text-sm">Game Over!</p>
      <%= if @is_host? do %>
        <.simple_form
          for={@start_form}
          class="text-center"
          phx-submit="reset-game"
          phx-change="change-reset-game"
        >
          <button class="text-sm text-sky-600 hover:underline" type="submit">Start a new game</button>
          <.input field={@start_form[:rounds]} type="range" min={1} max={20} />
          <p class="text-xs">{Form.input_value(@start_form, :rounds)} rounds</p>
        </.simple_form>
      <% else %>
        <p class="text-sm">Waiting for host to start a new game...</p>
      <% end %>
    </div>
    """
  end

  defp country_image(%{game_server: %GameServer{current_round: 0} = game_server, loading: false} = assigns) do
    assigns = assign(assigns, :is_host?, GameServer.player_is_host?(game_server, self()))

    ~H"""
    <div class="flex flex-col gap-4 items-center mb-8">
      <.globeule class="size-60" animate />
      <p class="font-mono text-sm">
        waiting for {if @is_host?, do: "you", else: "the host"} to start the game...
      </p>
    </div>
    """
  end

  defp country_image(%{game_server: %GameServer{current_round: 0}, loading: true} = assigns) do
    ~H"""
    <div class="flex flex-col gap-4 items-center mb-8">
      <p class="font-mono text-9xl text-primary animate-ping">{@starting_in}</p>
      <p class="font-mono text-sm">Game is starting!</p>
    </div>
    """
  end

  defp country_image(%{game_server: %GameServer{answer: %Country{}}} = assigns) do
    ~H"""
    <img class="w-64 mx-auto mb-8 country-image" src={image_path(@game_server.answer)} />
    """
  end

  defp country_image(assigns) do
    ~H"""
    <img class="w-64 mx-auto mb-8 country-image" src={image_path(@country)} />
    """
  end

  attr :country, Country, required: true
  attr :guess, Guess, required: true
  attr :reveal, :boolean, required: true
  attr :game_server, GameServer

  defp flash_result(assigns) do
    flash_state =
      case assigns do
        %{game_server: %GameServer{}} ->
          [show?: false]

        %{guess: %{correct?: true}} ->
          [show?: true, kind: :info, title: "Correct"]

        %{guess: %{correct?: false}, reveal: true} ->
          [show?: true, kind: :error, title: "Better Luck Next Time!"]

        _ ->
          [show?: false]
      end

    assigns = assign(assigns, flash_state)

    ~H"""
    <.flash :if={@show?} kind={@kind} title={@title}>
      <div class="flex gap-2 items-end">
        <p class="text-sm">
          The country is <span class="font-semibold text-primary underline">{@country.name}</span>
        </p>
        <.link
          target="_blank"
          href={@country.google_maps}
          class="text-primary hover:text-secondary hover:scale-125"
        >
          <.icon name="hero-map-pin" class="size-5" />
        </.link>
        <.link
          target="_blank"
          href={@country.wiki}
          class="text-primary hover:text-secondary hover:scale-125"
        >
          <.icon name="hero-information-circle" class="size-5" />
        </.link>
      </div>
    </.flash>
    """
  end

  def mock_game_server do
    arlo = %Player{
      name: "Arlo",
      role: :participant,
      pid: Pworldle.GameServerName.generate(),
      avatar_color: Pworldle.Helpers.random_hex_color()
    }

    mommy = %Player{
      name: "Mommy",
      role: :participant,
      pid: Pworldle.GameServerName.generate(),
      avatar_color: Pworldle.Helpers.random_hex_color()
    }

    daddy = %Player{name: "Daddy", role: :host, pid: self(), avatar_color: Pworldle.Helpers.random_hex_color()}

    josh = %Player{
      name: "Uncle Josh",
      role: :participant,
      pid: Pworldle.GameServerName.generate(),
      avatar_color: Pworldle.Helpers.random_hex_color()
    }

    tuna = %Player{
      name: "tuna",
      role: :participant,
      pid: Pworldle.GameServerName.generate(),
      avatar_color: Pworldle.Helpers.random_hex_color()
    }

    nono = %Player{
      name: "nono",
      role: :participant,
      pid: Pworldle.GameServerName.generate(),
      avatar_color: Pworldle.Helpers.random_hex_color()
    }

    supercalifragalistic = %Player{
      name: "supercalifragalistic",
      role: :participant,
      pid: Pworldle.GameServerName.generate(),
      avatar_color: Pworldle.Helpers.random_hex_color()
    }

    players = [arlo, mommy, daddy, josh, tuna, nono, supercalifragalistic]
    total_rounds = 20
    answer_countries = Enum.take_random(Countries.list_countries(), total_rounds)

    %GameServer{
      name: "123ABCD",
      players: Map.new(players, &{&1.pid, &1}),
      answer: Countries.get_random(),
      total_rounds: total_rounds,
      current_round: total_rounds,
      results:
        for round <- 1..20, reduce: %{} do
          acc -> Map.put(acc, round, %{winner: Enum.random(players), answer: Enum.at(answer_countries, round - 1)})
        end
    }
  end
end
