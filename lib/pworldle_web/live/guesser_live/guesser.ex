defmodule PworldleWeb.GuesserLive.Guesser do
  use PworldleWeb, :live_view

  alias Pworldle.Countries
  alias Pworldle.Country

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      socket =
        socket
        |> assign(country: Countries.get_random())
        |> assign(countries: Countries.list_countries())
        |> assign(guessed: false)
        |> assign(guess: "")
        |> assign(reveal: false)

      {:ok, socket}
    else
      socket =
        socket
        |> assign(country: %Country{})
        |> assign(countries: [])
        |> assign(guessed: false)
        |> assign(guess: "")
        |> assign(reveal: false)

      {:ok, socket}
    end
  end

  def countries_names(countries) do
    Enum.map(countries, fn c -> c.name end)
  end

  def message(correct, guess) do
    if correct do
      "Correct! The country is #{guess}"
    else
      "Incorrect!"
    end
  end

  def dismiss(socket) do
    assign(socket, guessed: false, reveal: false)
  end

  @impl true
  def handle_event("randomize", _, socket) do
    socket =
      socket
      |> dismiss()
      |> assign(country: Countries.get_random())

    {:noreply, socket}
  end

  @impl true
  def handle_event("give-up", _, %{assigns: %{country: country}} = socket) do
    {:noreply, assign(socket, reveal: true)}
  end

  @impl true
  def handle_event("guess", _, %{assigns: %{guess: guess, country: country}} = socket) do
    correct = guess === country.name

    socket =
      socket
      |> assign(guessed: true)
      |> assign(correct: correct)

    {:noreply, socket}
  end

  @impl true
  def handle_event("country-select", %{"value" => guess}, socket) do
    socket =
      socket
      |> assign(guess: guess)

    {:noreply, socket}
  end

  @impl true
  def handle_event("dismiss", _, socket) do
    {:noreply, dismiss(socket)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div>
      <.container>
        <.h2 class="dark:text-gray-600">Guess the Country!</.h2>
        <%= if @guessed do %>
          <.alert
            with_icon
            color={if @correct, do: "success", else: "danger"}
            label={message(@correct, @guess)}
            close_button_properties={["phx-click": "dismiss"]}
          />
        <% end %>
        <%= if @reveal do %>
          <.alert
            with_icon
            color="info"
            label={"The correct answer was #{@country.name}"}
            close_button_properties={["phx-click": "dismiss"]}
          />
        <% end %>
        <.button phx-click="randomize" label="Randomize" color="secondary" />
        <.button phx-click="give-up" label="I Give Up" color="info" />
        <img src={image_path(@country)} width="500" height="500" />
        <.select
          phx-click-away="country-select"
          phx-click="country-select"
          field={:country_name}
          options={countries_names(@countries)}
          value={@guess}
        />
        <.button phx-click="guess" label="Guess" />
      </.container>
    </div>
    """
  end
end
