defmodule PworldleWeb.PageController do
  use PworldleWeb, :controller

  def index(conn, _params) do
    render(conn, "index.html")
  end
end
