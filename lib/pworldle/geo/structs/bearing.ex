defmodule Pworldle.Geo.Structs.Bearing do
  alias Exmoji.EmojiChar
  defstruct [:degrees, :name, :emoji]
  @type t :: %__MODULE__{degrees: Integer.t(), name: String.t(), emoji: %EmojiChar{}}
end
