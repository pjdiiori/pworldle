defmodule PworldleWeb.Live.Component.GuessTable do
  alias Pworldle.Geo.Structs.{Distance, Bearing}
  alias Pworldle.{Guess, Country}
  use PworldleWeb, :component

  @spec get_guess(List.t(%Guess{}), Integer.t()) :: %Guess{}
  def get_guess(guesses, number) do
    with {nil, _} <- List.pop_at(guesses, number) do
      %Guess{}
    else
      {guess, _} -> guess
    end
  end

  defp guess_row(%{guesses: guesses, number: number} = assigns) do
    %{guessed_country: guessed_country, distance: distance, bearing: bearing} =
      get_guess(guesses, number)

    assigns =
      assigns
      |> assign(guessed_country: guessed_country)
      |> assign(distance: distance)
      |> assign(bearing: bearing)

    ~H"""
      <.tr>
        <.td>
          <%= if @guessed_country do %>
            <.badge color="gray" variant="outline" label="lg" size="lg"><%= @guessed_country.name %></.badge>
          <% end %>
        </.td>
        <.td>
          <%= if @distance do %>
            <.badge color="gray" variant="outline" label="lg" size="lg"><%= @distance.km.value %> <%= @distance.km.units %> </.badge>
          <% end %>
        </.td>
        <.td>
          <%= if @bearing do %>
            <.badge color="gray" variant="outline" label="lg" size="lg"><%= "#{@bearing.emoji}" %></.badge>
          <% end %>
        </.td>
        <.td>
          <%= if @distance do %>
            <.badge color="gray" variant="outline" label="lg" size="lg"><%= @distance.p.value %><%= @distance.p.units %></.badge>
          <% end %>
        </.td>
      </.tr>
    """
  end

  def guess_table(assigns) do
    ~H"""
    <.table>
      <.guess_row guesses={@guesses} number={0} />
      <.guess_row guesses={@guesses} number={1} />
      <.guess_row guesses={@guesses} number={2} />
      <.guess_row guesses={@guesses} number={3} />
      <.guess_row guesses={@guesses} number={4} />
      <.guess_row guesses={@guesses} number={5} />
    </.table>
    """
  end
end
