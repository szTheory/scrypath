defmodule WalkAppWeb.Router do
  use WalkAppWeb, :router

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {WalkAppWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
  end

  pipeline :api do
    plug :accepts, ["json"]
  end

  scope "/", WalkAppWeb do
    pipe_through :browser

    get "/", PageController, :home

    live "/posts", PostLive.Index
  end

  # Other scopes may use custom stacks.
  # scope "/api", WalkAppWeb do
  #   pipe_through :api
  # end
end
