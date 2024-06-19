defmodule PworldleWeb.LiveHelpers do
  # import Phoenix.LiveView
  # import Phoenix.Component

  # alias Phoenix.LiveView.JS

  def image_path(country) do
    "#{PworldleWeb.Endpoint.url()}/images/countries/#{country.code}.svg"
  end
end
