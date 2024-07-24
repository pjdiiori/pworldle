defmodule PworldleWeb.GuesserLive.Guesser.SwiftUI do
  use PworldleNative, [:render_component, format: :swiftui]

  import PworldleWeb.CoreComponents.SwiftUI
  import PworldleWeb.LiveHelpers

  def render(assigns, _interface) do
    ~LVN"""
    <VStack>
      <Button phx-click="dismiss">Random Country</Button>
      <Text>
        <%= @country.name %>
        <.image url={"/images/countries/#{@country.code}.svg"}>
          <:failure class="image-fail"/>
        </.image>
      </Text>
    </VStack>
    """
  end

end
