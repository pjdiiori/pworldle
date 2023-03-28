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
    |> assign(invalid: false)
  end

  @spec countries_names(List.t(%Country{})) :: List.t(String.t())
  def countries_names(countries) do
    Enum.map(countries, fn c -> c.name end)
  end

  def get_by_name(countries, name) do
    Enum.find(countries, fn c -> c.name === name end)
  end

  def dismiss(socket) do
    socket
    |> assign(guessed: false, reveal: false, country: Countries.get_random())
    |> clear_guesses()
  end

  def clear_guesses(socket) do
    assign(socket, guesses: [], guess: %Guess{})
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
  def handle_event("reveal", _, socket) do
    {:noreply, assign(socket, reveal: true)}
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
    if selected_country !== "" do
      guess = create_guess(get_by_name(countries, selected_country), country)

      if guess in guesses do
        {:noreply, assign(socket, invalid: true)}
      else
        socket =
          socket
          |> assign(guess: guess)
          |> assign(guessed: true)
          |> assign(guesses: guesses ++ [guess])
          |> assign(reveal: length(guesses) === 5)

        {:noreply, socket}
      end
    else
      {:noreply, assign(socket, invalid: true)}
    end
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
        <img class="w-64 mx-auto mb-5" src={image_path(@country)} />
        <.card class="max-w-lg mx-auto !bg-card !shadow-lg !shadow-gray-700">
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
            <.button phx-click="randomize" label="Randomize" class="w-1/2 !bg-randomize" size="xs" />
            <.button phx-click="reveal" label="I Give Up" class="w-1/2 !bg-giveup" size="xs" />
          </div>
          </.card>
      </.container>
    """
  end
end
