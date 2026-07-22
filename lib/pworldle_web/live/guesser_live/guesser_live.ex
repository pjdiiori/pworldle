defmodule PworldleWeb.GuesserLive do
  @moduledoc false
  use PworldleWeb, :live_view

  import LiveSelect

  alias Ecto.Changeset
  alias Pworldle.Countries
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

  # def handle_event("live_select_blur", %{"id" => ls_id}, socket) do
  #   send_update(LiveSelect.Component, id: ls_id, value: "")

  #   {:noreply, assign(socket, :form, guess_form(%{"country" => ""}))}
  # end

  def handle_event("select-country", %{"guess" => attrs}, socket) do
    {:noreply, assign(socket, :form, guess_form(attrs))}
  end

  def handle_event("submit-guess", %{"guess" => %{"country" => ""}}, socket), do: {:noreply, socket}

  def handle_event("submit-guess", %{"guess" => attrs}, socket) do
    changeset = guess_changeset(attrs)
    guesses = socket.assigns.guesses

    case Enum.find(
           socket.assigns.countries,
           &(String.downcase(&1.name) == String.downcase(attrs["country"]))
         ) do
      nil ->
        {:noreply, socket}

      guessed_country ->
        guess = Guesses.create_guess(guessed_country, socket.assigns.country)

        if guess in guesses do
          {:error, changeset} =
            changeset
            |> Changeset.add_error(:country, "already guessed!")
            |> Changeset.apply_action(:guess)

          {:noreply, assign(socket, :form, guess_form(changeset))}
        else
          {:noreply,
           socket
           |> assign(:form, guess_form(%{"country" => ""}))
           |> assign(:guess, guess)
           |> assign(:guesses, [guess | guesses])
           |> assign(:reveal, length(guesses) == 5)
           |> assign(:search_results, reset_search_results(socket.assigns.countries))}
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
    "/images/countries/#{country.code}.svg"
  end

  defp pick_emoji(bearing, correct?) do
    if correct? do
      "#{Exmoji.from_short_name("tada")}"
    else
      "#{bearing.emoji}"
    end
  end

  defp reset_search_results(countries), do: Enum.map(countries, & &1.name)
end
