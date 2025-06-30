defmodule PworldleWeb.GuesserLive.Guesser do
  use PworldleWeb, :live_view
  # use PworldleNative, :live_view

  alias Ecto.Changeset
  alias Pworldle.{Guess, Countries, Guesses}

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(country: Countries.get_random())
     |> assign(countries: Countries.list_countries())
     |> assign(form: guess_form())
     |> assign(guess: %Guess{})
     |> assign(guesses: [])}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <.flash :if={@guess.correct?} kind={:info} title="Correct!">
      <p>
        The country is
        <.link
          target="_blank"
          href={@guess.guessed_country.google_maps}
          class="text-sm font-semibold leading-6 text-primary hover:text-secondary transition-colors"
        >
          {@guess.guessed_country.name}
        </.link>
      </p>
    </.flash>

    <div class="mx-auto min-h-screen p-4">
      <div class="max-w-2xl mx-auto">
        <img class="w-64 mx-auto mb-8 rounded-lg" src={image_path(@country)} />
        <div class="bg-white rounded-xl shadow-2xl overflow-hidden border-2 border-accent/20">
          <div class="bg-gradient-to-r from-primary to-secondary p-4">
            <h2 class="text-white text-xl font-bold text-center">What Country is This?</h2>
          </div>
          <div class="p-6">
            <.table rows={@guesses} id="guess-table" class="w-full mb-6">
              <:col :let={guess} label="Country" class="font-semibold text-primary">
                {guess.guessed_country.name}
              </:col>
              <:col :let={guess} label="Distance" class="text-secondary">
                {guess.distance.km.value} #{guess.distance.km.units}
              </:col>
              <:col :let={guess} label="Bearing" class="text-center">
                <span class="text-2xl">{pick_emoji(guess.bearing, guess.correct?)}</span>
              </:col>
              <:col :let={guess} label="%" class="text-warning font-medium">
                {guess.distance.p.value} #{guess.distance.p.units}
              </:col>
            </.table>
            <.simple_form for={@form} phx-submit="guess" phx-change="change" class="mb-6">
              <div class="flex gap-4 items-start">
                <.input
                  type="select"
                  field={@form[:country]}
                  options={Enum.map(@countries, &{&1.name, &1.name})}
                  prompt="Select a country..."
                  disabled={@guess.correct?}
                  class="flex-1 border-2 border-secondary/30 focus:border-secondary focus:ring-secondary/20 rounded-lg"
                />
                <.button
                  type="submit"
                  class="bg-secondary hover:bg-primary text-white font-semibold py-2 px-6 rounded-lg transition-colors duration-200 disabled:opacity-50 disabled:cursor-not-allowed"
                  disabled={@guess.correct?}
                >
                  Guess
                </.button>
              </div>
            </.simple_form>
            <div class="flex gap-4">
              <.button
                phx-click="dismiss"
                class="flex-1 bg-accent hover:bg-warning text-primary font-semibold py-3 px-4 rounded-lg transition-colors duration-200"
              >
                Randomize
              </.button>
              <.button
                phx-click="reveal"
                class="flex-1 bg-warning hover:bg-danger text-white font-semibold py-3 px-4 rounded-lg transition-colors duration-200"
              >
                I Give Up
              </.button>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  @impl true
  def handle_event("dismiss", _, socket), do: {:noreply, dismiss(socket)}
  def handle_event("reveal", _, socket), do: {:noreply, assign(socket, reveal: true)}
  @impl true
  def handle_event("change", %{"guess" => attrs}, socket) do
    {:noreply, assign(socket, :form, guess_form(attrs))}
  end

  def handle_event("guess", %{"guess" => %{"country" => ""}}, socket), do: {:noreply, socket}

  def handle_event("guess", %{"guess" => attrs}, socket) do
    changeset = guess_changeset(attrs)
    guesses = socket.assigns.guesses

    guess =
      socket.assigns.countries
      |> Enum.find(&(&1.name == attrs["country"]))
      |> Guesses.create_guess(socket.assigns.country)

    if guess in guesses do
      {:error, changeset} =
        changeset
        |> Changeset.add_error(:country, "already guessed!")
        |> Changeset.apply_action(:guess)

      {:noreply, assign(socket, :form, guess_form(changeset))}
    else
      {:noreply,
       socket
       |> assign(:form, guess_form())
       |> assign(:guess, guess)
       |> assign(:guesses, guesses ++ [guess])
       |> assign(:reveal, length(guesses) == 5)}
    end
  end

  defp guess_form(attrs_or_changeset \\ %{})
  defp guess_form(changeset = %Changeset{}), do: to_form(changeset, as: :guess)
  defp guess_form(attrs), do: attrs |> guess_changeset() |> guess_form()

  defp guess_changeset(attrs) do
    Changeset.cast({%{}, %{country: :string}}, attrs, [:country])
  end

  defp dismiss(socket) do
    socket
    |> assign(:country, Countries.get_random())
    |> assign(:guess, %Guess{})
    |> assign(:guesses, [])
  end

  defp image_path(country) do
    "#{PworldleWeb.Endpoint.url()}/images/countries/#{country.code}.svg"
  end

  defp pick_emoji(bearing, correct?) do
    if correct? do
      "#{Exmoji.from_short_name("tada")}"
    else
      "#{bearing.emoji}"
    end
  end
end
