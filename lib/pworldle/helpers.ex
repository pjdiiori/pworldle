defmodule Pworldle.Helpers do
  @moduledoc false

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

  @doc """
  Generates a random hex color.

  ## Options

  * `not` - The color to avoid generating
  """
  @spec random_hex_color(opts :: Keyword.t()) :: String.t()
  def random_hex_color(opts \\ []) do
    old_color = opts[:not]

    new_color =
      for _rgb <- [:r, :g, :b], reduce: "#" do
        acc ->
          acc <> (0..255 |> Enum.random() |> Integer.to_string(16) |> String.pad_leading(2, "0"))
      end

    if new_color == old_color, do: random_hex_color(opts), else: new_color
  end
end
