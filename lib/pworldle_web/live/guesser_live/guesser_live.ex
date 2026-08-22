defmodule PworldleWeb.GuesserLive do
  @moduledoc false
  use PworldleWeb, :live_view

  import LiveSelect

  alias Ecto.Changeset
  alias Pworldle.Countries
  alias Pworldle.Country
  alias Pworldle.GameServer
  alias Pworldle.GameServer.PubSub
  alias Pworldle.Guess
  alias Pworldle.Guesses

  @total_countries 245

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
     |> assign(:game_server, %{
       name: nil,
       loading: false,
       start_form: start_form(),
       join_form: join_form(),
       players: [],
       rounds: 0
     })}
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

  def handle_event("submit-guess", %{"guess" => %{"country" => ""}}, socket), do: {:noreply, socket}

  def handle_event("submit-guess", %{"guess" => attrs}, socket) do
    %{guesses: guesses, country: country} = socket.assigns
    changeset = guess_changeset(attrs)

    case Enum.find(Countries.list_countries(), &(normalize_string(&1.name) == normalize_string(attrs["country"]))) do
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
    {:noreply, update(socket, :game_server, &%{&1 | join_form: join_form(attrs)})}
  end

  def handle_event("join-game-server", %{"join_server" => attrs}, socket) do
    changeset = join_game_sever_changeset(attrs)

    socket =
      with {:ok, %{player_name: player_name, game_server_name: server_name}} <- Changeset.apply_action(changeset, :submit),
           {:ok, %{players: players, rounds: rounds}} <- GameServer.join(server_name, player_name) do
        PubSub.sub(server_name)

        socket
        |> update(:game_server, &%{&1 | name: server_name, players: players, rounds: rounds})
        |> put_flash(:info, "Successfully joined the server")
      else
        {:error, %Changeset{} = changeset} ->
          update(socket, :game_server, &%{&1 | join_form: join_form(changeset)})

        {:error, :name_taken} ->
          {:error, changeset} =
            changeset
            |> Changeset.add_error(:player_name, "name already taken")
            |> Changeset.apply_action(:validate)

          update(socket, :game_server, &%{&1 | join_form: join_form(changeset)})

        {:error, :server_not_found} ->
          {:error, changeset} =
            changeset
            |> Changeset.add_error(:game_server_name, "game server not found")
            |> Changeset.apply_action(:validate)

          update(socket, :game_server, &%{&1 | join_form: join_form(changeset)})

        {:error, :game_already_started} ->
          put_flash(socket, :error, "Too slow! That game already started.")

        _error ->
          put_flash(socket, :error, "Oops, something went wrong!")
      end

    {:noreply, socket}
  end

  def handle_event("change-game-server-settings", %{"start_server" => attrs}, socket) do
    {:noreply, update(socket, :game_server, &%{&1 | start_form: start_form(attrs)})}
  end

  def handle_event("start-game-server", %{"start_server" => attrs}, socket) do
    changeset = start_game_server_changeset(attrs)

    with {:ok, %{player_name: player_name, rounds: rounds}} <- Changeset.apply_action(changeset, :submit),
         {:ok, _game_server_pid} <- GameServer.new(self(), player_name, rounds) do
      {:noreply, update(socket, :game_server, &%{&1 | loading: true})}
    else
      {:error, %Changeset{} = changeset} ->
        {:noreply, update(socket, :game_server, &%{&1 | start_form: start_form(changeset)})}

      _error ->
        {:noreply, put_flash(socket, :error, "Uh oh, an error occurred starting the server.")}
    end
  end

  @impl true
  def handle_info({:server_started, %{game_server_name: game_server_name, player: player}}, socket) do
    :timer.sleep(2000)
    PubSub.sub(game_server_name)

    {:noreply, update(socket, :game_server, &%{&1 | name: game_server_name, players: [player], loading: false})}
  end

  def handle_info(%{event: "player_joined", payload: %{players: players, new_player: new_player}}, socket) do
    {:noreply,
     socket
     |> update(:game_server, &%{&1 | players: players})
     |> put_flash(:info, "#{new_player.name} just joined the server")}
  end

  defp guess_form(attrs_or_changeset \\ %{})
  defp guess_form(%Changeset{} = changeset), do: to_form(changeset, as: :guess)
  defp guess_form(attrs), do: attrs |> guess_changeset() |> guess_form()

  defp guess_changeset(attrs) do
    Changeset.cast({%{}, %{country: :string}}, attrs, [:country])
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

  defp start_form(attrs_or_changeset \\ %{})
  defp start_form(%Changeset{} = changeset), do: to_form(changeset, as: :start_server)
  defp start_form(attrs), do: attrs |> start_game_server_changeset() |> start_form()

  defp start_game_server_changeset(attrs) do
    types = %{player_name: :string, rounds: :integer}

    {%{rounds: 10}, types}
    |> Changeset.cast(attrs, Map.keys(types))
    |> Changeset.validate_required([:player_name])
  end

  defp join_form(attrs_or_changeset \\ %{})
  defp join_form(%Changeset{} = changeset), do: to_form(changeset, as: :join_server)
  defp join_form(attrs), do: attrs |> join_game_sever_changeset() |> join_form()

  defp join_game_sever_changeset(attrs) do
    types = %{player_name: :string, game_server_name: :string}
    fields = Map.keys(types)

    {%{}, types}
    |> Changeset.cast(attrs, fields)
    |> Changeset.validate_required(fields)
  end

  attr :size, :integer, default: 20
  attr :animate, :atom, values: [true, false, :on_hover], default: false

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
        class={"size-#{@size} scale-[1.231] bg-gradient-to-r from-primary to-secondary #{@animate}"}
      />
    </div>
    """
  end

  attr :game_server, :map, required: true
  attr :total_countries, :integer, default: @total_countries

  defp game_server_modal_content(%{game_server: %{loading: true}} = assigns) do
    ~H"""
    <.globeule size={20} animate />
    <p>setting up your server...</p>
    """
  end

  defp game_server_modal_content(%{game_server: %{name: name}} = assigns) when is_binary(name) do
    ~H"""
    <p>Share this code with your friends so they can join the server:</p>
    <p class="text-3xl border border-secondary bg-accent/20 rounded-lg p-2">{@game_server.name}</p>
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
            class="h-10 bg-secondary hover:bg-primary text-white"
            phx-click={
              JS.show(to: "#join-server-form")
              |> JS.show(to: "#modal-back-button")
              |> JS.hide(to: "#join-or-start")
            }
          >
            Join a Server
          </.button>
          or
          <.button
            class="h-10 bg-primary hover:bg-primary text-white"
            phx-click={
              JS.show(to: "#start-server-form")
              |> JS.show(to: "#modal-back-button")
              |> JS.hide(to: "#join-or-start")
            }
          >
            Start a Server
          </.button>
        </div>
      </div>
    </div>
    <.simple_form
      id="start-server-form"
      for={@game_server.start_form}
      phx-change="change-game-server-settings"
      phx-submit="start-game-server"
      class="modal-form hidden"
    >
      <div class="flex flex-col gap-4 items-center">
        <p>Start up a new server, then share the server name with friends.</p>
        <div class="flex gap-4">
          <.input field={@game_server.start_form[:player_name]} placeholder="your name" />
          <.input
            field={@game_server.start_form[:rounds]}
            label={"#{Phoenix.HTML.Form.input_value(@game_server.start_form, :rounds)} rounds"}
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
      for={@game_server.join_form}
      phx-change="change-game-server-settings"
      phx-submit="join-game-server"
      class="modal-form hidden"
    >
      <div class="flex flex-col gap-4 items-center">
        <p>Join a friend's server by entering the server name in here.</p>
        <div class="flex gap-4">
          <.input field={@game_server.join_form[:game_server_name]} placeholder="server name" />
          <.input field={@game_server.join_form[:player_name]} placeholder="your name" />
        </div>
        <.button class="h-10 bg-secondary hover:bg-primary text-white" type="submit">
          Join the Server
        </.button>
      </div>
    </.simple_form>
    """
  end

  attr :country, Country, required: true
  attr :guess, Guess, required: true
  attr :reveal, :boolean, required: true

  defp flash_result(assigns) do
    flash_state =
      case assigns do
        %{guess: %{correct?: true}} -> [show?: true, kind: :info, title: "Correct"]
        %{guess: %{correct?: false}, reveal: true} -> [show?: true, kind: :error, title: "Better Luck Next Time!"]
        _ -> [show?: false]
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
end
