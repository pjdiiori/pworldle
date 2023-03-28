defmodule PworldleWeb.Live.Component.GuessTable do
  use PworldleWeb, :component
  alias Pworldle.Geo.Structs.{Distance, Bearing}
  alias Pworldle.{Guess, Country}
  alias Exmoji

  @spec get_guess(List.t(%Guess{}), Integer.t()) :: %Guess{}
  def get_guess(guesses, number) do
    with {nil, _} <- List.pop_at(guesses, number) do
      %Guess{}
    else
      {guess, _} -> guess
    end
  end

  def pick_emoji(bearing, correct?) do
    if correct? do
      "#{Exmoji.from_short_name("tada")}"
    else
      "#{bearing.emoji}"
    end
  end

  defp guess_row(%{guesses: guesses, number: number} = assigns) do
    %{guessed_country: guessed_country, distance: distance, bearing: bearing, correct?: correct?} =
      get_guess(guesses, number)

    assigns =
      assigns
      |> assign(guessed_country: guessed_country)
      |> assign(distance: distance)
      |> assign(bearing: bearing)
      |> assign(correct?: correct?)

    ~H"""
      <.tr style="height: 26px; border: none;" class="!bg-card" >
        <.td class="!p-0 w-1/2" style="height: 32px;">
          <.badge
            style="width: 99%; height: 26px; padding: 0px; border: none;"
            class="!bg-table !text-tabletext"
            size="lg"
            label={ if @guessed_country, do: @guessed_country.name}
          />
        </.td>
        <.td class="!p-0 w-1/4" style="height: 32px;">
          <.badge
            style="width: 98%; height: 26px; padding: 0px; border: none;"
            class="!bg-table !text-tabletext"
            size="lg"
            label={ if @distance, do: "#{@distance.km.value} #{@distance.km.units}"}
          />
        </.td>
        <.td class="!p-0 w-3/32" style="height: 32px;">
          <.badge
            style="width: 95%; height: 26px; padding: 0px; border: none;"
            class="!bg-table !text-tabletext"
            size="lg"
            label={ if @bearing, do: pick_emoji(@bearing, @correct?)}
          />
        </.td>
        <.td class="!p-0 w-5/32" style="height: 32px;">
          <.badge
            style="width: 95%; height: 26px; padding: 0px; border: none;"
            class="!bg-table !text-tabletext"
            size="lg"
            label={ if @distance, do: "#{@distance.p.value} #{@distance.p.units}"}
          />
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
