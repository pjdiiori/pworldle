defmodule PworldleWeb.GuesserLive.Guesser.SwiftUI do
  use PworldleNative, [:render_component, format: :swiftui]

  def render(assigns, _interface) do
    ~LVN"""
    <VStack>
      <Button phx-click="dismiss">Random Country</Button>
      <Text>
        <%= @country.name %>
      </Text>
    </VStack>
    """
  end
end
