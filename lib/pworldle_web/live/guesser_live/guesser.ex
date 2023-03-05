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
      {:ok, socket}
    else
      socket =
        socket
        |> assign(country: %Country{})
        |> assign(countries: [])
      {:ok, socket}
    end
  end

  def countries(countries) do
    Enum.map(countries, fn c -> c.name end)
  end

  @impl true
  def render(assigns) do
    ~H"""
    <h1>Guess the Country!</h1>

    <img src={image_path(@country)} />
    <ul>
      <%= countries(@countries) %>
    </ul>
    """
  end
end
