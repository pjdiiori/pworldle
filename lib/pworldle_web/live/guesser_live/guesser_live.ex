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
     |> assign(:made_selection?, false)
     |> assign(:country, Countries.get_random())
     |> assign(:country_options, country_options())
     |> assign(:form, guess_form())
     |> assign(:guess, %Guess{})
     |> assign(:guesses, [])}
  end

  @impl true
  def handle_event("dismiss", _, socket), do: {:noreply, dismiss(socket)}
  def handle_event("reveal", _, socket), do: {:noreply, assign(socket, reveal: true)}

  def handle_event("live_select_change", %{"text" => search_text, "id" => id}, socket) do
    search_results = search_countries(socket.assigns.country_options, search_text)

    send_update(LiveSelect.Component, id: id, options: search_results)

    {:noreply,
     socket
     |> assign(:form, guess_form(%{"country" => search_text}))
     |> assign(:live_select_options, search_results)}
  end

  def handle_event("select-country", %{"guess" => attrs}, socket) do
    {:noreply,
     socket
     |> assign(:form, guess_form(attrs))
     |> assign(:made_selection?, true)
     |> push_event("focus-element", %{"id" => "guess-button"})}
  end

  def handle_event("submit-guess", %{"guess" => %{"country" => ""}}, socket), do: {:noreply, socket}

  def handle_event("submit-guess", %{"guess" => attrs}, socket) do
    %{guesses: guesses, country: country} = socket.assigns
    changeset = guess_changeset(attrs)

    case Enum.find(Countries.list_countries(), &(normalize_string(&1.name) == normalize_string(attrs["country"]))) do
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
            |> assign(:made_selection?, false)
            |> push_event("focus-element", %{"id" => "guess_country_text_input"})
            |> then(&if(guess.correct?, do: push_event(&1, "confetti", %{}), else: &1))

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

  defp search_countries(country_options, search_text) do
    normalized_search = normalize_string(search_text)
    contains = &(normalize_string(&1) =~ normalized_search)
    jaro = fn n -> n |> normalize_string() |> String.jaro_distance(normalized_search) >= 0.75 end

    country_options
    |> Enum.reduce_while([], fn %{value: name, label: label} = option, acc ->
      cond do
        normalized_search == normalize_string(name) -> {:halt, [option]}
        normalized_search == normalize_string(label) -> {:halt, [option]}
        contains.(name) || contains.(label) || jaro.(name) || jaro.(label) -> {:cont, [option | acc]}
        true -> {:cont, acc}
      end
    end)
    |> Enum.reverse()
  end

  defp normalize_string(string) do
    string
    |> String.downcase()
    |> String.normalize(:nfd)
    |> String.replace(~r/\p{Mn}/u, "")
  end

  defp country_options do
    Enum.map(Countries.list_countries(), fn
      %{name: "Andorra"} -> %{label: "Andorra", value: "Andorra"}
      %{name: "Côte d'Ivoire"} -> %{label: "Ivory Coast", value: "Côte d'Ivoire"}
      %{name: name, aliases: [common_name | _rest]} -> %{label: common_name, value: name}
    end)
  end

  attr :country, Country, required: true
  attr :guess, Guess, required: true
  attr :reveal, :boolean, required: true

  defp flash_result(assigns) do
    flash_state =
      case assigns do
        %{guess: %{correct?: true}} -> [show?: true, kind: :info, title: "Correct"]
        %{guess: %{correct?: false}, reveal: true} -> [show?: true, kind: :error, title: "Better Luck Next Time!"]
        _ -> [show?: false]
      end

    assigns = assign(assigns, flash_state)

    ~H"""
    <.flash :if={@show?} kind={@kind} title={@title}>
      <div class="flex gap-2 items-end">
        <p class="text-sm">
          The country is <span class="font-semibold text-primary underline">{@country.name}</span>
        </p>
        <.link
          target="_blank"
          href={@country.google_maps}
          class="text-primary hover:text-secondary hover:scale-125"
        >
          <.icon name="hero-map-pin" class="size-5" />
        </.link>
        <.link
          target="_blank"
          href={@country.wiki}
          class="text-primary hover:text-secondary hover:scale-125"
        >
          <.icon name="hero-magnifying-glass" class="size-5" />
        </.link>
      </div>
    </.flash>
    """
  end
end
