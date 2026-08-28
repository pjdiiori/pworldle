defmodule PworldleWeb.GuesserLive do
  @moduledoc false
  use PworldleWeb, :live_view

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
     |> assign(:game_over, false)}
  end

  @impl true
  def handle_event("dismiss", _, socket), do: {:noreply, dismiss(socket)}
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
      wtf ->
        dbg(wtf)
        {:noreply, put_flash(socket, :error, "Something went terribly wrong.")}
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
          put_flash(socket, :error, "Something went wrong!")
      end

    {:noreply, socket}
  end

  def handle_event("change-game-server-settings", %{"start_server" => attrs}, socket) do
    {:noreply, assign(socket, :start_game_server_form, start_form(attrs))}
  end

  def handle_event("start-game-server", %{"start_server" => attrs}, socket) do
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
          put_flash(socket, :error, "Uh oh, an error occurred starting the server.")
      end

    {:noreply, socket}
  end

  def handle_event("start-game", _, socket) do
    GameServer.start_game(socket.assigns.game_server.name, self())
    {:noreply, assign(socket, :game_server_loading, true)}
  end

  def handle_event("leave-server", _, socket) do
    game_server_name = socket.assigns.game_server.name

    :ok = PubSub.unsub(game_server_name)
    :ok = GameServer.leave(game_server_name, self())
    {:noreply, socket |> assign(:game_server, nil) |> put_flash(:info, "You left the server")}
  end

  def handle_event("shut-down-server", _, socket) do
    game_server_name = socket.assigns.game_server.name

    :ok = PubSub.unsub(game_server_name)
    :ok = GameServer.shut_down(game_server_name)
    {:noreply, socket |> assign(:game_server, nil) |> put_flash(:info, "Server shut down")}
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
     |> put_flash(:info, "#{new_player.name} just joined the server")}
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
    %{winner: %Player{} = player, answer: %Country{} = answer} = game_server.results[previous_round]

    {flash_kind, flash_msg} =
      if player.pid == self() do
        {:info, "You got it! The answer was #{answer.name}"}
      else
        {:error, "#{player.name} got it! The answer was #{answer.name}"}
      end

    {:noreply,
     socket
     |> dismiss()
     |> assign(:game_server, game_server)
     |> clear_flash()
     |> put_flash(flash_kind, flash_msg)}
  end

  def handle_info(%Broadcast{event: "game_over", payload: %GameServer{} = game_server}, socket) do
    winner = determine_winner(game_server)
    i_won? = winner.pid == self()

    {:noreply,
     socket
     |> assign(game_over: true, game_server: game_server)
     |> clear_flash()
     |> then(fn socket ->
       if i_won? do
         socket
         |> put_flash(:info, "You are the winner!")
         |> push_event("confetti", %{})
       else
         put_flash(socket, :error, "#{winner.name} is the winner! Better luck next time!")
       end
     end)}
  end

  def handle_info(%Broadcast{event: "player_left", payload: %{player_left: player, game_server: game_server}}, socket) do
    {:noreply, socket |> assign(:game_server, game_server) |> put_flash(:error, "#{player.name} left")}
  end

  def handle_info(%Broadcast{event: "server_shut_down"}, socket) do
    {:noreply, socket |> assign(:game_server, nil) |> put_flash(:error, "The host shut the server down. Game Over!")}
  end

  @impl true
  def terminate(_reason, %{assigns: %{game_server: %GameServer{} = game_server}}) do
    if GameServer.player_is_host?(game_server, self()) do
      GameServer.shut_down(game_server.name)
    else
      GameServer.leave(game_server.name, self())
    end

    :ok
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
    |> Changeset.validate_required([:player_name])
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

  defp image_path(country) do
    filename = "#{String.downcase(country.code)}.svg"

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

  defp determine_winner(game_server) do
    game_server.results
    |> Enum.frequencies_by(&elem(&1, 1).winner)
    |> Enum.max_by(&elem(&1, 1))
    |> elem(0)
  end

  attr :country, Country, required: true
  attr :game_server, GameServer
  attr :loading, :boolean, default: false
  attr :starting_in, :string

  defp country_image(%{game_server: %GameServer{current_round: 0}, loading: false} = assigns) do
    ~H"""
    <div class="flex flex-col gap-4 items-center mb-8">
      <.globeule class="size-60" animate />
      <p class="font-mono text-sm">waiting for the host to start the game...</p>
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

  attr :animate, :atom, values: [true, false, :on_hover], default: false
  attr :class, :string, default: ""

  defp globeule(assigns) do
    assigns =
      update(assigns, :animate, fn
        :on_hover -> "group-hover:animate-globe-cycle"
        true -> "animate-globe-cycle"
        _ -> ""
      end)

    ~H"""
    <div class="flex w-fit h-fit rounded-full bg-gradient-to-l from-sky-600 to-sky-300 group">
      <.icon
        name="hero-globe-americas-solid hero-globe-asia-australia-solid hero-globe-europe-africa-solid"
        class={"scale-[1.231] bg-gradient-to-r from-primary to-secondary #{@animate} #{@class}"}
      />
    </div>
    """
  end

  attr :game_server, GameServer
  attr :rest, :global

  defp globeule_trophy(assigns) do
    ~H"""
    <div
      class="relative flex flex-col items-center group cursor-pointer"
      {@rest}
    >
      <.icon
        name="hero-trophy"
        class="size-8 bg-primary z-10 group-hover:translate-y-0.5 transition-all"
      />
      <div class="absolute -top-1 group-hover:-translate-y-2 transition-all">
        <.globeule animate={!!@game_server || :on_hover} class="size-5" />
      </div>
    </div>
    """
  end

  attr :id, :string, required: true
  attr :game_server, GameServer
  attr :size, :atom, values: [:sm, :lg], default: :lg

  # rename to code
  defp game_server_name(%{game_server: %GameServer{}} = assigns) do
    assigns =
      assign(
        assigns,
        case assigns.size do
          :sm ->
            [
              container_class: "p-1 pt-0",
              label_class: "scale-90 tracking tighter",
              name_class: "text-md",
              icon_size: "size-5"
            ]

          :lg ->
            [container_class: "p-2 pt-0.5", label_class: "px-1", name_class: "text-3xl", icon_size: "size-6"]
        end
      )

    ~H"""
    <fieldset class={"#{@container_class} border-2 border-primary/70 bg-sky-200 rounded-lg font-mono"}>
      <legend class={"#{@label_class} italic text-primary/70 text-xs"}>Game Server</legend>
      <div class="relative group">
        <p
          id={@id}
          class={"#{@name_class} flex gap-1 items-center text-primary/70 tracking-widest game-server-name cursor-pointer"}
          phx-hook="CopyToClipboard"
        >
          {@game_server.name}
          <.icon
            id={"#{@id}-clipboard-icon"}
            name="hero-clipboard-document-list"
            class={"#{@icon_size} hidden group-hover:flex"}
          />
        </p>
        <span
          id={"#{@id}-copied-message"}
          class="pointer-events-none absolute -top-6 left-1/2 -translate-x-1/2 scale-90 whitespace-nowrap rounded bg-primary px-2 py-0.5 text-xs text-white opacity-0 transition-all duration-200 ease-out"
        >
          Copied
        </span>
      </div>
    </fieldset>
    """
  end

  defp game_server_name(assigns), do: ~H""

  attr :game_server, GameServer
  attr :loading, :boolean, default: false
  attr :join_form, Form, required: true
  attr :start_form, Form, required: true

  defp game_server_modal_content(%{loading: true} = assigns) do
    ~H"""
    <.globeule class="size-20" animate />
    <p>setting up your server...</p>
    """
  end

  defp game_server_modal_content(%{game_server: %GameServer{}} = assigns) do
    assigns = assign(assigns, :is_host?, GameServer.player_is_host?(assigns.game_server, self()))

    ~H"""
    <p>Server {if @is_host?, do: "created", else: "joined"} successfully.</p>
    <div class="flex flex-col items-center gap-2">
      <p>Share this code with your friends so they can join the server:</p>
      <.game_server_name id="mini-game-server-name" game_server={@game_server} />
    </div>
    <%= if @is_host? do %>
      <div class="absolute bottom-4 right-4">
        <.tooltip text="shut down server">
          <.icon
            name="hero-archive-box-x-mark-solid"
            class="size-6 hover:scale-110 cursor-pointer bg-danger"
            phx-click={"shut-down-server" |> JS.push() |> hide_modal("game-server-modal")}
          />
        </.tooltip>
      </div>
    <% else %>
      <div class="absolute bottom-4 left-4">
        <.tooltip text="leave the server">
          <.icon
            name="hero-arrow-left-start-on-rectangle"
            class="size-6 hover:scale-110 cursor-pointer bg-danger"
            phx-click={"leave-server" |> JS.push() |> hide_modal("game-server-modal")}
          />
        </.tooltip>
      </div>
    <% end %>
    """
  end

  defp game_server_modal_content(assigns) do
    ~H"""
    <div class="absolute top-6 left-5">
      <button
        id="modal-back-button"
        phx-click={JS.hide() |> JS.hide(to: ".modal-form") |> JS.show(to: "#join-or-start")}
        type="button"
        class="flex-none opacity-20 hover:opacity-40 hidden"
      >
        <.icon name="hero-arrow-left" class="size-5" />
      </button>
    </div>
    <div id="join-or-start">
      <div class="flex flex-col gap-4 items-center">
        <p>Join a game server to compete with friends! Who can guess each country the fastest?</p>
        <div class="flex gap-4 items-center">
          <.button
            class="h-10 bg-primary hover:bg-primary text-white"
            phx-click={
              JS.show(to: "#start-server-form")
              |> JS.show(to: "#modal-back-button")
              |> JS.hide(to: "#join-or-start")
              |> JS.focus(to: "#start_server_player_name")
            }
          >
            Start a Server
          </.button>
          or
          <.button
            class="h-10 bg-secondary hover:bg-primary text-white"
            phx-click={
              JS.show(to: "#join-server-form")
              |> JS.show(to: "#modal-back-button")
              |> JS.hide(to: "#join-or-start")
              |> JS.focus(to: "#join_server_game_server_name")
            }
          >
            Join a Server
          </.button>
        </div>
      </div>
    </div>
    <.simple_form
      id="start-server-form"
      for={@start_form}
      phx-change="change-game-server-settings"
      phx-submit="start-game-server"
      class="modal-form hidden"
    >
      <div class="flex flex-col gap-4 items-center">
        <p>Start up a new server, then share the server code with friends.</p>
        <div class="flex gap-4">
          <.input field={@start_form[:player_name]} placeholder="your name" autocomplete="off" />
          <.input
            field={@start_form[:rounds]}
            label={"#{Form.input_value(@start_form, :rounds)} rounds"}
            type="range"
            min={5}
            max={20}
          />
        </div>
        <.button class="h-10 bg-secondary hover:bg-primary text-white" type="submit">
          Start a Server
        </.button>
      </div>
    </.simple_form>
    <.simple_form
      id="join-server-form"
      for={@join_form}
      phx-change="change-game-server-settings"
      phx-submit="join-game-server"
      class="modal-form hidden"
    >
      <div class="flex flex-col gap-4 items-center">
        <p>Join a friend's server by entering the server name in here.</p>
        <div class="flex gap-4">
          <.input
            field={@join_form[:game_server_name]}
            placeholder="server name"
            autocomplete="off"
          />
          <.input field={@join_form[:player_name]} placeholder="your name" autocomplete="off" />
        </div>
        <.button class="h-10 bg-secondary hover:bg-primary text-white" type="submit">
          Join the Server
        </.button>
      </div>
    </.simple_form>
    """
  end

  attr :game_server, GameServer

  defp scoreboard(%{game_server: %GameServer{}} = assigns) do
    ~H"""
    <div class="font-mono bg-gray-400/90 rounded-lg border-2 border-gray-600 text-gray-700 flex flex-col divide-y divide-gray-500">
      <div class="flex justify-between items-center">
        <span class="p-1">Round {@game_server.current_round}</span>
        <span class="text-xs flex flex-col items-center border-l border-gray-500 p-1">
          <p>{@game_server.total_rounds}</p>
          <p>Rounds</p>
        </span>
      </div>
      <ul class="p-1">
        <li
          :for={{_pid, player} <- @game_server.players}
          class="flex items-center p-1 gap-1"
        >
          <span
            style={avatar_style(player.avatar_color)}
            class="flex gap-1 px-1 rounded-md items-center"
          >
            <.icon
              name={if player.role == :host, do: "hero-user-circle", else: "hero-user"}
              class="size-5"
            />
            {player.name}
          </span>
          <div class="flex gap-1 overflow-y-scroll">
            <img
              :for={country <- get_player_wins(@game_server, player)}
              class="w-6 country-thumbnail"
              src={image_path(country)}
            />
          </div>
        </li>
      </ul>
    </div>
    """
  end

  defp scoreboard(assigns), do: ~H""

  defp get_player_wins(game_server, %Player{pid: player_pid}) do
    for {_round, %{winner: %Player{pid: ^player_pid}, answer: country}} <- game_server.results do
      country
    end
  end

  defp avatar_style("#" <> hex_color = color) do
    # Convert hex to RGB
    {r, _} = hex_color |> String.slice(0, 2) |> Integer.parse(16)
    {g, _} = hex_color |> String.slice(2, 2) |> Integer.parse(16)
    {b, _} = hex_color |> String.slice(4, 2) |> Integer.parse(16)

    # Calculate relative luminance using the formula from WCAG
    # https://www.w3.org/WAI/GL/wiki/Relative_luminance
    color_luminance = (0.299 * r + 0.587 * g + 0.114 * b) / 255

    contrast_factor = if color_luminance > 0.5, do: -100, else: 100

    """
    color: rgb(#{contrast(r, g, b, contrast_factor)});
    background-color: #{color};
    """
  end

  defp contrast(r, g, b, factor) do
    "#{r + factor} #{g + factor} #{b + factor}"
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

  # def mock_game_server do
  #   players = %{
  #     1 => %Player{name: "Arlo", role: :participant, pid: 1, avatar_color: Helpers.random_hex_color()},
  #     2 => %Player{name: "Mommy", role: :participant, pid: 2, avatar_color: Helpers.random_hex_color()},
  #     self() => %Player{name: "Daddy", role: :host, pid: self(), avatar_color: Helpers.random_hex_color()},
  #     4 => %Player{name: "Uncle Josh", role: :participant, pid: 4, avatar_color: Helpers.random_hex_color()}
  #   }

  #   %GameServer{
  #     name: "123ABCD",
  #     players: players,
  #     answer: Countries.get_random(),
  #     total_rounds: 5,
  #     current_round: 5,
  #     results: %{
  #       1 => %{winner: players[1], answer: Countries.get_random()},
  #       2 => %{winner: players[1], answer: Countries.get_random()},
  #       3 => %{winner: players[2], answer: Countries.get_random()},
  #       4 => %{winner: players[self()], answer: Countries.get_random()}
  #     }
  #   }
  # end
end
