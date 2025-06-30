defmodule PworldleWeb.GuesserLive.Guesser do
  use PworldleWeb, :live_view
  # use PworldleNative, :live_view

  import PworldleWeb.Live.Component.GuessTable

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
          class="text-sm font-semibold leading-6 text-zinc-900 hover:text-zinc-700"
        >
          {@guess.guessed_country.name}
        </.link>
      </p>
    </.flash>

    <div class="mx-auto" max_width="sm">
      <img class="w-64 mx-auto mb-5" src={image_path(@country)} />
      <div class="max-w-lg mx-auto !bg-card !shadow-lg !shadow-gray-700">
        <div>
          <.guess_table guesses={@guesses} />
        </div>
        <div>
          <.simple_form for={@form} phx-submit="guess" phx-change="change" class="m-4">
            <div class="flex gap-4 items-start">
              <.input
                type="select"
                field={@form[:country]}
                options={Enum.map(@countries, &{&1.name, &1.name})}
                prompt="Select a country..."
                disabled={@guess.correct?}
              />
              <.button type="submit" class="bg-green-600 h-10 w-24" disabled={@guess.correct?}>
                Guess
              </.button>
            </div>
          </.simple_form>
        </div>
        <div class="flex justify-around p-4">
          <.button phx-click="dismiss" class="w-1/3 bg-blue-600">Randomize</.button>
          <.button phx-click="reveal" class="w-1/3 bg-indigo-500">I Give Up</.button>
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
end
