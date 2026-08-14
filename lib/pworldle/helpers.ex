defmodule Pworldle.Helpers do
  @moduledoc false
  @spec safe_get_in(map() | struct(), [term()]) :: term() | nil
  def safe_get_in(map_or_struct, fields) do
    get_in(map_or_struct, Enum.map(fields, &apply(Access, :key, &1)))
  end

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
