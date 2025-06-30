defmodule PworldleWeb.Live.Component.GuessTable do
  use PworldleWeb, :html

  alias Pworldle.Guess
  alias Exmoji

  def guess_table(assigns) do
    ~H"""
    <.table rows={@guesses} id="guess-table">
      <:col :let={guess} label="Country">{guess.guessed_country.name}</:col>
      <:col :let={guess} label="Distance">{guess.distance.km.value} #{guess.distance.km.units}</:col>
      <:col :let={guess} label="Bearing">{pick_emoji(guess.bearing, guess.correct?)}</:col>
      <:col :let={guess} label="%">{guess.distance.p.value} #{guess.distance.p.units}</:col>
    </.table>
    """
  end

  def pick_emoji(bearing, correct?) do
    if correct? do
      "#{Exmoji.from_short_name("tada")}"
    else
      "#{bearing.emoji}"
    end
  end
end
