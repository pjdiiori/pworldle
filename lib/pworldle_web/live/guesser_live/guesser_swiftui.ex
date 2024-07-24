defmodule PworldleWeb.GuesserLive.Guesser.SwiftUI do
  use PworldleNative, [:render_component, format: :swiftui]

  def render(assigns, _interface) do
    ~LVN"""
    <VStack>
      <Text>
        Yo whats up
      </Text>
    </VStack>
    """
  end
end
