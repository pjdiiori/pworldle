defmodule PworldleWeb.GuesserLive do
  use PworldleWeb, :live_view
  use PworldleNative, :live_view

  alias Ecto.Changeset
  alias Pworldle.{Guess, Countries, Guesses}

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:reveal, false)
     |> assign(:country, Countries.get_random())
     |> assign(:countries, Enum.sort_by(Countries.list_countries(), & &1.name))
     |> assign_new(:search_results, & &1.countries)
     |> assign_new(
       :options,
       &for(c <- &1.countries, do: {c.name, c.name})
     )
     |> assign(:typeahead, false)
     |> assign(:current_focus, -1)
     |> assign(:form, guess_form())
     |> assign(:guess, %Guess{})
     |> assign(:guesses, [])}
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

  def handle_event("guess", %{"country" => country}, socket) do
    handle_event("guess", %{"guess" => %{"country" => country}}, socket)
  end

  def handle_event("guess", %{"guess" => attrs}, socket) do
    dbg(attrs)

    changeset = guess_changeset(attrs)
    guesses = socket.assigns.guesses

    case Enum.find(
           socket.assigns.countries,
           &(String.downcase(&1.name) == String.downcase(attrs["country"]))
         ) do
      nil ->
        IO.inspect("nil")
        {:noreply, socket}

      country ->
        dbg(country)
        guess = Guesses.create_guess(country, socket.assigns.country)
        dbg(guess)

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
    |> assign(:reveal, false)
    |> assign(:country, Countries.get_random())
    |> assign(:guess, %Guess{})
    |> assign(:guesses, [])
  end

  defp image_path(country) do
    "/images/countries/#{country.code}.svg"
  end

  defp pick_emoji(bearing, correct?) do
    if correct? do
      "#{Exmoji.from_short_name("tada")}"
    else
      "#{bearing.emoji}"
    end
  end
end
