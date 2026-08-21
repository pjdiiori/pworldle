defmodule Pworldle.Helpers do
  @moduledoc false

  @doc """
  The same as get_in/2, except wraps all fields in Access.key/1 to be nil safe for maps or structs.
  """
  @spec safe_get_in(map() | struct(), [term()]) :: term() | nil
  def safe_get_in(map_or_struct, fields) do
    get_in(map_or_struct, Enum.map(fields, &apply(Access, :key, &1)))
  end

  @doc """
  Call the `on_tick/1` function every second, counting down from `starting_second`, until calling the `on_zero/0`
  function when the countdown hits zero.

    - `on_tick/1`: an anonymous function called each second, which receives the current second as it's only argument
    - `on_zero/0`: an anonymous function called when the countdown hits 0
  """
  @spec countdown(integer(), (integer() -> any()), fun()) :: :ok
  def countdown(starting_second, on_tick, on_zero) do
    starting_second
    |> Stream.iterate(fn
      0 ->
        on_zero.()

      countdown ->
        on_tick.(countdown)
        :timer.sleep(1000)
        countdown - 1
    end)
    |> Stream.take(starting_second + 2)
    |> Stream.run()
  end
end
