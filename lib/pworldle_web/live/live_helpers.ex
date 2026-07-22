defmodule PworldleWeb.LiveHelpers do
  # import Phoenix.LiveView
  # import Phoenix.Component
  @moduledoc false

  # alias Phoenix.LiveView.JS

  def image_path(country) do
    "/images/countries/#{country.code}.svg"
  end
end
