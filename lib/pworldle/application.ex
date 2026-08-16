defmodule Pworldle.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      PworldleWeb.Telemetry,
      {DNSCluster, query: Application.get_env(:pworldle, :dns_cluster_query) || :ignore},
      {Phoenix.PubSub, name: Pworldle.PubSub},
      # Start the Finch HTTP client for sending emails
      {Finch, name: Pworldle.Finch},
      # Start a worker by calling: Pworldle.Worker.start_link(arg)
      # {Pworldle.Worker, arg},
      # Start to serve requests, typically the last entry
      PworldleWeb.Endpoint,
      {Registry, keys: :unique, name: Pworldle.GameServerRegistry}
    ]

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: Pworldle.Supervisor]
    Supervisor.start_link(children, opts)
  end

  # Tell Phoenix to update the endpoint configuration
  # whenever the application is updated.
  @impl true
  def config_change(changed, _new, removed) do
    PworldleWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
