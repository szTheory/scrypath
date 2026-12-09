defmodule WalkAppWeb.PageController do
  use WalkAppWeb, :controller

  def home(conn, _params) do
    render(conn, :home)
  end
end
