defmodule WalkApp.Application do
  # See https://elixir.hexdocs.pm/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      WalkAppWeb.Telemetry,
      WalkApp.Repo,
      {Oban, Application.fetch_env!(:walk_app, Oban)},
      {DNSCluster, query: Application.get_env(:walk_app, :dns_cluster_query) || :ignore},
      {Phoenix.PubSub, name: WalkApp.PubSub},
      # Start a worker by calling: WalkApp.Worker.start_link(arg)
      # {WalkApp.Worker, arg},
      # Start to serve requests, typically the last entry
      WalkAppWeb.Endpoint
    ]

    # See https://elixir.hexdocs.pm/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: WalkApp.Supervisor]
    Supervisor.start_link(children, opts)
  end

  # Tell Phoenix to update the endpoint configuration
  # whenever the application is updated.
  @impl true
  def config_change(changed, _new, removed) do
    WalkAppWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
