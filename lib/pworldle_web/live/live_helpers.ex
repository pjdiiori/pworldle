defmodule PworldleWeb.LiveHelpers do
  import Phoenix.LiveView
  import Phoenix.LiveView.Helpers

  alias Phoenix.LiveView.JS

  def image_path(country) do
    "#{PworldleWeb.Endpoint.url()}/images/countries/#{country.code}.svg"
  end

  @doc """
  Renders a live component inside a modal.

  The rendered modal receives a `:return_to` option to properly update
  the URL when the modal is closed.

  ## Examples

      <.modal return_to={Routes.country_index_path(@socket, :index)}>
        <.live_component
          module={PworldleWeb.CountryLive.FormComponent}
          id={@country.id || :new}
          title={@page_title}
          action={@live_action}
          return_to={Routes.country_index_path(@socket, :index)}
          country: @country
        />
      </.modal>
  """
end
