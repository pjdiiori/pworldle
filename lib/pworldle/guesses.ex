defmodule Pworldle.Guesses do
  @moduledoc false
  import Pworldle.GeoUtils

  alias Pworldle.Country
  alias Pworldle.Guess

  @spec create_guess(Country.t(), Country.t()) :: Guess.t()
  def create_guess(guessed, answer_country) do
    %Guess{
      guessed_country: guessed,
      answer_country: answer_country,
      distance: distance(guessed, answer_country),
      bearing: bearing(guessed, answer_country),
      correct?: guessed == answer_country
    }
  end
end
