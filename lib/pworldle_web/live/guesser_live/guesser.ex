defmodule PworldleWeb.GuesserLive.Guesser do
  use PworldleWeb, :live_view
  # use PworldleNative, :live_view

  alias Ecto.Changeset
  alias Pworldle.{Guess, Countries, Guesses, Country}

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:country, Countries.get_random())
     |> assign(:countries, Countries.list_countries())
     |> assign_new(:search_results, & &1.countries)
     |> assign(:typeahead, false)
     |> assign(:current_focus, -1)
     |> assign(:form, guess_form())
     |> assign(:guess, %Guess{})
     |> assign(:guesses, [])}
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
          {@country.name}
        </.link>
      </p>
    </.flash>

    <div class="mx-auto min-h-screen p-4">
      <div class="max-w-2xl mx-auto">
        <img class="w-64 mx-auto mb-8 rounded-lg country-image" src={image_path(@country)} />
        <div class="bg-white rounded-xl shadow-2xl border border-accent/20">
          <div class="bg-gradient-to-r from-primary to-secondary p-4 rounded-t-xl">
            <h2 class="text-white text-xl font-bold text-center">What Country is This?</h2>
          </div>
          <div class="p-6 flex flex-col gap-4">
            <.simple_form
              for={@form}
              phx-submit="guess"
              phx-change="change"
              class="grid grid-cols-4 gap-4"
            >
              <div class="col-span-3 relative">
                <.input
                  field={@form[:country]}
                  prompt="Select a country..."
                  disabled={@guess.correct?}
                  phx-click="show-typeahead"
                  phx-click-away="hide-typeahead"
                  phx-keydown="set-focus"
                  autocomplete="off"
                />
                <ul
                  :if={@typeahead}
                  class="absolute z-10 top-full left-0 w-full max-h-80 overflow-y-auto bg-gray-100 rounded-lg shadow-lg flex flex-col"
                >
                  <li
                    :for={{country, i} <- Enum.with_index(@search_results)}
                    class={[
                      "text-primary hover:bg-gray-300 cursor-pointer p-2",
                      i == @current_focus && "bg-gray-300"
                    ]}
                    phx-click="select-country"
                    phx-value-country={country.name}
                  >
                    {country.name}
                  </li>
                </ul>
              </div>
              <.button
                type="submit"
                class="col-span-1 bg-secondary hover:bg-primary text-white"
                disabled={@guess.correct?}
              >
                Guess
              </.button>
            </.simple_form>
            <.table rows={@guesses} id="guess-table" class="w-full">
              <:col :let={guess} label="" class="font-semibold">
                {guess.guessed_country.name}
              </:col>
              <:col :let={guess} label="" class="text-center">
                <%!-- add delimiter --%>
                {guess.distance.km.value} {guess.distance.km.units}
              </:col>
              <:col :let={guess} label="" class="text-center">
                <span class="text-2xl">{pick_emoji(guess.bearing, guess.correct?)}</span>
              </:col>
              <:col :let={guess} label="" class="text-center">
                {guess.distance.p.value} {guess.distance.p.units}
              </:col>
            </.table>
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
  def handle_event("show-typeahead", _, socket), do: {:noreply, assign(socket, :typeahead, true)}

  def handle_event("hide-typeahead", _, socket),
    do: {:noreply, assign(socket, typeahead: false, current_focus: -1)}

  def handle_event("set-focus", %{"key" => "Escape"}, socket),
    do: {:noreply, assign(socket, typeahead: false, current_focus: -1)}

  def handle_event("set-focus", %{"key" => "ArrowDown"}, socket) do
    search_results = socket.assigns.search_results

    {:noreply,
     socket
     |> assign(:typeahead, true)
     |> update(:current_focus, &min(&1 + 1, length(search_results) - 1))}
  end

  def handle_event("set-focus", %{"key" => "ArrowUp"}, socket),
    do: {:noreply, update(socket, :current_focus, &max(&1 - 1, 0))}

  def handle_event("set-focus", %{"key" => "Enter"}, socket) do
    case Enum.at(socket.assigns.search_results, socket.assigns.current_focus) do
      nil ->
        {:noreply, socket}

      country ->
        {:noreply, assign(socket, :form, guess_form(%{"country" => country.name}))}
    end
  end

  def handle_event("set-focus", _attrs, socket), do: {:noreply, socket}

  def handle_event("change", %{"guess" => attrs}, socket) do
    countries = socket.assigns.countries
    country_name = String.downcase(attrs["country"])

    {:noreply,
     socket
     |> assign(:typeahead, true)
     |> assign(:form, guess_form(attrs))
     |> assign(
       :search_results,
       Enum.filter(countries, &(String.downcase(&1.name) =~ country_name))
     )}
  end

  def handle_event("select-country", attrs, socket) do
    {:noreply,
     socket
     |> assign(:typeahead, false)
     |> assign(:form, guess_form(attrs))}
  end

  def handle_event("guess", %{"guess" => %{"country" => ""}}, socket), do: {:noreply, socket}

  def handle_event("guess", %{"guess" => attrs}, socket) do
    changeset = guess_changeset(attrs)
    guesses = socket.assigns.guesses

    case Enum.find(
           socket.assigns.countries,
           &(String.downcase(&1.name) == String.downcase(attrs["country"]))
         ) do
      nil ->
        {:noreply, socket}

      country ->
        guess = Guesses.create_guess(country, socket.assigns.country)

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
           |> assign(:guesses, [guess | guesses])
           |> assign(:reveal, length(guesses) == 5)
           |> assign(:typeahead, false)
           |> assign(:search_results, socket.assigns.countries)}
        end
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
