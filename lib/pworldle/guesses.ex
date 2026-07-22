defmodule Pworldle.Guesses do
  @moduledoc false
  import Pworldle.GeoUtils

  alias Pworldle.Guess

  def create_guess(guessed, compared_to) do
    %Guess{
      guessed_country: guessed,
      compared_to: compared_to,
      distance: distance(guessed, compared_to),
      bearing: bearing(guessed, compared_to),
      correct?: guessed == compared_to
    }
  end
end
