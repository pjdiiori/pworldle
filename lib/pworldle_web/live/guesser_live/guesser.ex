defmodule PworldleWeb.GuesserLive.Guesser do
  use PworldleWeb, :live_view
  import PworldleWeb.Live.Component.GuessTable
  import Pworldle.Guesses
  # alias Pworldle.Geo.Structs.{Distance, Bearing}
  alias Pworldle.{Guess, Countries, Country}

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      socket =
        socket
        |> default_assigns()
        |> assign(country: Countries.get_random())
        |> assign(countries: Countries.list_countries())

      {:ok, socket}
    else
      {:ok, default_assigns(socket)}
    end
  end

  def default_assigns(socket) do
    socket
    |> assign(country: %Country{})
    |> assign(countries: [])
    |> assign(selected_country: "")
    |> assign(guess: %Guess{})
    |> assign(guesses: [])
    |> assign(selected_country: "")
    |> assign(guessed: false)
    |> assign(reveal: false)
  end

  def countries_names(countries) do
    Enum.map(countries, fn c -> c.name end)
  end

  def get_by_name(countries, name) do
    Enum.find(countries, fn c -> c.name === name end)
  end

  def message(%{country: country}) do
    "The country is #{country.name}."
  end

  def dismiss(socket) do
    assign(socket, guessed: false, reveal: false)
  end

  def clear_guesses(socket) do
    assign(socket, guesses: [])
  end

  @impl true
  def handle_event("randomize", _, socket) do
    socket =
      socket
      |> dismiss()
      |> clear_guesses()
      |> assign(country: Countries.get_random())

    {:noreply, socket}
  end

  @impl true
  def handle_event("give-up", _, socket) do
    socket =
      socket
      |> clear_guesses()
      |> assign(reveal: true)

    {:noreply, socket}
  end

  @impl true
  def handle_event(
        "guess",
        _,
        %{
          assigns: %{
            selected_country: selected_country,
            country: country,
            guesses: guesses,
            countries: countries
          }
        } = socket
      ) do
    guess = create_guess(get_by_name(countries, selected_country), country)

    socket =
      socket
      |> assign(guess: guess)
      |> assign(guessed: true)
      |> assign(guesses: guesses ++ [guess])

    {:noreply, socket}
  end

  @impl true
  def handle_event(
        "country-select",
        %{"value" => selected_country},
        socket
      ) do
    {:noreply, assign(socket, selected_country: selected_country)}
  end

  @impl true
  def handle_event("dismiss", _, socket) do
    {:noreply, dismiss(socket)}
  end

  @impl true
  def render(assigns) do
    ~H"""
      <.container class="mx-auto" max_width="sm">
        <%= if @guessed && @guess.correct? do %>
          <.alert
            with_icon
            color={"success"}
            heading={"Correct!"}
            close_button_properties={["phx-click": "dismiss"]}
          >
            <%= message(assigns) %>
            <br>
            <br>
            <.button link_type="a" target="_blank" to={@country.google_maps} color="primary" label="View on Google Maps" size="xs" />
          </.alert>
        <% end %>
        <%= if @reveal do %>
          <.alert
            with_icon
            color="info"
            heading={"The correct answer was #{@country.name}"}
            close_button_properties={["phx-click": "dismiss"]}
          >
          <.button link_type="a" target="_blank" to={@country.google_maps} color="primary" label="View on Google Maps" size="xs" />
          </.alert>
        <% end %>
        <img class="w-64 mx-auto mb-5" src={image_path(@country)} />
        <.card class="max-w-lg mx-auto">
          <.card_content>
            <.guess_table
              guesses={@guesses}
            />
          </.card_content>
          <.card_footer>
            <div class="flex flex-row">
              <.select
                phx-click-away="country-select"
                phx-click="country-select"
                field={:country_name}
                options={countries_names(@countries)}
                value={@selected_country}
              />
              <.button phx-click="guess" label="Guess" />
            </div>
          </.card_footer>
          <div class="flex flex-row">
            <.button phx-click="randomize" label="Randomize" color="warning" class="w-1/2" size="xs" />
            <.button phx-click="give-up" label="I Give Up" color="danger" class="w-1/2" size="xs" />
          </div>
          </.card>
      </.container>
    """
  end
end
