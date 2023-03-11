defmodule PworldleWeb.Live.Component.GuessTable do
  alias Pworldle.Country
  use PworldleWeb, :component

  @spec get_guess(list(struct()), integer()) :: struct()
  def get_guess(guesses, number) do
    with {nil, _} <- List.pop_at(guesses, number) do
      %Country{}
    else
      {guess, _} -> guess
    end
  end

  def guess_table(assigns) do
    ~H"""
    <.table>
    <.tr>
      <.td>
        <.badge color="gray" variant="outline" label="lg" size="lg"><%= get_guess(@guesses, 0).name %></.badge>
      </.td>
      <.td>
        <.badge color="gray" variant="outline" label="lg" size="lg">Distance</.badge>
      </.td>
      <.td>
        <.badge color="gray" variant="outline" label="lg" size="lg">↘️</.badge>
      </.td>
      <.td>
        <.badge color="gray" variant="outline" label="lg" size="lg">45%</.badge>
      </.td>
    </.tr>
    <.tr>
      <.td>
        <.badge color="gray" variant="outline" label="lg" size="lg">{{@guess2}}</.badge>
      </.td>
      <.td>
        <.badge color="gray" variant="outline" label="lg" size="lg">DISTANCE</.badge>
      </.td>
      <.td>
        <.badge color="gray" variant="outline" label="lg" size="lg">↘️</.badge>
      </.td>
      <.td>
        <.badge color="gray" variant="outline" label="lg" size="lg">45%</.badge>
      </.td>
    </.tr>
    <.tr>
      <.td>
        <.badge color="gray" variant="outline" label="lg" size="lg">guess3</.badge>
      </.td>
      <.td>
        <.badge color="gray" variant="outline" label="lg" size="lg">DISTANCE</.badge>
      </.td>
      <.td>
        <.badge color="gray" variant="outline" label="lg" size="lg">↘️</.badge>
      </.td>
      <.td>
        <.badge color="gray" variant="outline" label="lg" size="lg">45%</.badge>
      </.td>
    </.tr>
    <.tr>
      <.td>
        <.badge color="gray" variant="outline" label="lg" size="lg">guess4</.badge>
      </.td>
      <.td>
        <.badge color="gray" variant="outline" label="lg" size="lg">DISTANCE</.badge>
      </.td>
      <.td>
        <.badge color="gray" variant="outline" label="lg" size="lg">↘️</.badge>
      </.td>
      <.td>
        <.badge color="gray" variant="outline" label="lg" size="lg">45%</.badge>
      </.td>
    </.tr>
    <.tr>
      <.td>
        <.badge color="gray" variant="outline" label="lg" size="lg">GUESS</.badge>
      </.td>
      <.td>
        <.badge color="gray" variant="outline" label="lg" size="lg">DISTANCE</.badge>
      </.td>
      <.td>
        <.badge color="gray" variant="outline" label="lg" size="lg">↘️</.badge>
      </.td>
      <.td>
        <.badge color="gray" variant="outline" label="lg" size="lg">45%</.badge>
      </.td>
    </.tr>
    <.tr>
      <.td>
        <.badge color="gray" variant="outline" label="lg" size="lg">GUESS</.badge>
      </.td>
      <.td>
        <.badge color="gray" variant="outline" label="lg" size="lg">DISTANCE</.badge>
      </.td>
      <.td>
        <.badge color="gray" variant="outline" label="lg" size="lg">↘️</.badge>
      </.td>
      <.td>
        <.badge color="gray" variant="outline" label="lg" size="lg">45%</.badge>
      </.td>
    </.tr>
    </.table>
    """
  end
end
