defmodule PworldleWeb.GuesserLive do
  @moduledoc false
  use PworldleWeb, :live_view

  import LiveSelect

  alias Ecto.Changeset
  alias Pworldle.Countries
  alias Pworldle.Country
  alias Pworldle.GameServer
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
     |> assign(:game_server_id, nil)
     |> assign(:game_server_loading, false)
     |> assign(:game_server_form, game_server_form())}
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

  def handle_event("game-server-settings", %{"game_server" => attrs}, socket) do
    {:noreply, assign(socket, :game_server_form, game_server_form(attrs))}
  end

  def handle_event("new-game-server", %{"game_server" => attrs}, socket) do
    changeset = game_server_changeset(attrs)

    with {:ok, %{player_name: player_name, rounds: rounds}} <- Changeset.apply_action(changeset, :submit),
         {:ok, game_server_pid} <- GameServer.new(self(), player_name, rounds) do
      {:noreply,
       socket
       |> assign(:game_server_pid, game_server_pid)
       |> assign(:game_server_loading, true)}
    else
      {:error, %Changeset{} = changeset} ->
        {:noreply, assign(socket, :game_server_form, game_server_form(changeset))}

      _error ->
        {:noreply, put_flash(socket, :error, "Uh oh, an error occurred starting the server.")}
    end
  end

  @impl true
  def handle_info({:host_info, %{game_server_id: _, player: _} = info}, socket) do
    :timer.sleep(2000)
    {:noreply, socket |> assign(info) |> assign(:game_server_loading, false)}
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

  attr :game_server_id, :string
  attr :game_server_loading, :boolean
  attr :game_server_form, Phoenix.HTML.Form

  defp game_server_modal_content(%{game_server_loading: true} = assigns) do
    ~H"""
    <span class="absolute size-16 top-16 rounded-full bg-gradient-to-l from-sky-600 to-sky-300" />
    <.icon
      name="hero-globe-americas-solid hero-globe-asia-australia-solid hero-globe-europe-africa-solid"
      class="size-20 bg-gradient-to-r from-primary to-secondary animate-globe-cycle"
    />
    <p>setting up your server...</p>
    """
  end

  defp game_server_modal_content(%{game_server_id: id} = assigns) when is_binary(id) do
    ~H"""
    <p>Share this code with your friends so they can join your server:</p>
    <p class="text-2xl border border-secondary bg-accent/20 rounded-lg p-2">{@game_server_id}</p>
    """
  end

  defp game_server_modal_content(assigns) do
    ~H"""
    <p>Start a game server to compete with friends! Who can guess all the countries first?</p>
    <.simple_form
      for={@game_server_form}
      phx-change="game-server-settings"
      phx-submit="new-game-server"
    >
      <div class="flex flex-col gap-5 items-center">
        <div class="flex gap-4">
          <.input field={@game_server_form[:player_name]} placeholder="your name" />
          <.input
            field={@game_server_form[:rounds]}
            label={"#{Phoenix.HTML.Form.input_value(@game_server_form, :rounds)} rounds"}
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
    """
  end

  defp game_server_form(attrs_or_changeset \\ %{})
  defp game_server_form(%Changeset{} = changeset), do: to_form(changeset, as: :game_server)
  defp game_server_form(attrs), do: attrs |> game_server_changeset() |> game_server_form()

  defp game_server_changeset(attrs) do
    types = %{player_name: :string, rounds: :integer}

    {%{rounds: 10}, types}
    |> Changeset.cast(attrs, [:player_name, :rounds])
    |> Changeset.validate_required([:player_name])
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
