defmodule PworldleWeb.GuesserLive.Guesser do
  use PworldleWeb, :live_view

  use LiveViewNative.LiveView,
    formats: [:swiftui],
    layouts: [
      swiftui: {PworldleWeb.Layouts.SwiftUI, :app}
    ]

  import LiveViewNative.Component
  import PworldleWeb.Live.Component.GuessTable

  alias Pworldle.{Guess, Countries, Guesses}

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(country: Countries.get_random())
     |> assign(countries: Countries.list_countries())
     |> assign(selected_country: "")
     |> assign(guess: %Guess{})
     |> assign(guesses: [])
     |> assign(guessed: false)
     |> assign(reveal: false)
     |> assign(invalid: false)}
  end

  @impl true
  def render(%{format: :swiftui} = assigns) do
    ~LVN"""
    <VStack>
      <Text>
        Yo whats up
      </Text>
    </VStack>
    """
  end

  def render(assigns) do
    ~H"""
    <.container class="mx-auto" max_width="sm">
      <img class="w-64 mx-auto mb-5" src={image_path(@country)} />
      <.card class="max-w-lg mx-auto !bg-card !shadow-lg !shadow-gray-700">
        <.card_content>
          <.guess_table guesses={@guesses} />
        </.card_content>
        <.card_footer>
          <div class="flex flex-row">
            <.select
              phx-click-away="country-select"
              phx-click="country-select"
              field={:country_name}
              options={Enum.map(@countries, & &1.name)}
              value={@selected_country}
              disabled={@guess.correct?}
              class="!bg-select !text-tabletext"
            />
            <.button
              phx-click="guess"
              label="Guess"
              class="!bg-guess !text-gray-700"
              disabled={@guess.correct?}
            />
          </div>
        </.card_footer>
        <div class="flex flex-row">
          <.button phx-click="dismiss" label="Randomize" class="w-1/2 !bg-randomize" size="xs" />
          <.button phx-click="reveal" label="I Give Up" class="w-1/2 !bg-giveup" size="xs" />
        </div>
      </.card>
    </.container>
    """
  end

  @impl true
  def handle_event("dismiss", _, socket), do: {:noreply, dismiss(socket)}
  def handle_event("reveal", _, socket), do: {:noreply, assign(socket, reveal: true)}

  def handle_event("country-select", params, socket),
    do: {:noreply, assign(socket, selected_country: params["value"])}

  def handle_event("guess", _, socket) do
    guess =
      socket.assigns.countries
      |> Enum.find(&(&1.name == socket.assigns.selected_country))
      |> Guesses.create_guess(socket.assigns.country)

    if guess in socket.assigns.guesses do
      {:noreply, assign(socket, invalid: true)}
    else
      socket =
        socket
        |> assign(guess: guess)
        |> assign(guessed: true)
        |> assign(guesses: socket.assigns.guesses ++ [guess])
        |> assign(reveal: length(socket.assigns.guesses) == 5)

      {:noreply, socket}
    end
  end

  def dismiss(socket) do
    socket
    |> assign(:guessed, false)
    |> assign(:reveal, false)
    |> assign(:country, Countries.get_random())
    |> assign(:guess, %Guess{})
    |> assign(:guesses, [])
  end
end
