defmodule PworldleWeb.GuesserLive do
  @moduledoc false
  use PworldleWeb, :live_view

  import LiveSelect

  alias Ecto.Changeset
  alias Pworldle.Countries
  alias Pworldle.Country
  alias Pworldle.Guess
  alias Pworldle.Guesses

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:reveal, false)
     |> assign(:country, Countries.get_random())
     |> assign(:countries, Enum.sort_by(Countries.list_countries(), & &1.name))
     |> assign_new(:search_results, &reset_search_results(&1.countries))
     |> assign(:typeahead, false)
     |> assign(:current_focus, -1)
     |> assign(:form, guess_form())
     |> assign(:guess, %Guess{})
     |> assign(:guesses, [])}
  end

  @impl true
  def handle_event("dismiss", _, socket), do: {:noreply, dismiss(socket)}
  def handle_event("reveal", _, socket), do: {:noreply, assign(socket, reveal: true)}

  def handle_event("live_select_change", %{"text" => search_text, "id" => ls_id}, socket) do
    lower = &String.downcase(&1)

    search_results =
      for %{name: name} <- socket.assigns.countries, lower.(name) =~ lower.(search_text), do: name

    send_update(LiveSelect.Component, id: ls_id, options: search_results)

    {:noreply, socket}
  end

  def handle_event("select-country", %{"guess" => attrs}, socket) do
    {:noreply,
     socket
     |> assign(:form, guess_form(attrs))
     |> push_event("focus-element", %{"id" => "guess-button"})}
  end

  def handle_event("submit-guess", %{"guess" => %{"country" => ""}}, socket), do: {:noreply, socket}

  def handle_event("submit-guess", %{"guess" => attrs}, socket) do
    %{guesses: guesses, countries: countries, country: country} = socket.assigns
    changeset = guess_changeset(attrs)

    case Enum.find(countries, &(String.downcase(&1.name) == String.downcase(attrs["country"]))) do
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
            |> assign(:search_results, reset_search_results(countries))
            |> push_event("focus-element", %{"id" => "guess_country_text_input"})

          socket = if guess.correct?, do: push_event(socket, "confetti", %{}), else: socket

          {:noreply, socket}
        end
    end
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

  defp reset_search_results(countries), do: Enum.map(countries, & &1.name)

  attr :country, Country, required: true

  defp flash_link(assigns) do
    ~H"""
    <p class="flex gap-1">
      The country is
      <.link
        target="_blank"
        href={@country.google_maps}
        class="flex text-sm font-semibold leading-6 items-center text-primary hover:text-secondary transition-colors underline"
      >
        {@country.name} <.icon name="hero-arrow-top-right-on-square-micro" class="size-3 mb-1" />
      </.link>
    </p>
    """
  end
end
