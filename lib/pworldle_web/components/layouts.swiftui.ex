defmodule PworldleWeb.Layouts.SwiftUI do
  use PworldleNative, [:layout, format: :swiftui]

  embed_templates "layouts_swiftui/*"
end
