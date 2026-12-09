defmodule WalkAppWeb.PostsLive do
  use WalkAppWeb, :live_view

  alias WalkApp.Content

  @per_page 5

  def mount(_params, _session, socket) do
    {:ok, assign(socket, q: "", page: 1, posts: [], total: 0, total_pages: 0)}
  end

  def handle_params(params, _uri, socket) do
    q = Map.get(params, "q", "")
    page = params |> Map.get("page", "1") |> parse_page()

    {:ok, result} = Content.search_posts(q, status: "published", page: [number: page, size: @per_page])

    {:noreply,
     assign(socket,
       q: q,
       page: page,
       posts: result.records,
       total: result.page[:total_hits] || 0,
       total_pages: result.page[:total_pages] || 0
     )}
  end

  def handle_event("search", %{"q" => q}, socket) do
    {:noreply, push_patch(socket, to: ~p"/posts?#{[q: q, page: 1]}")}
  end

  def render(assigns) do
    ~H"""
    <form phx-submit="search">
      <input type="text" name="q" value={@q} placeholder="Search posts" />
      <button type="submit">Search</button>
    </form>
    <p>{@total} posts found</p>
    <ul>
      <li :for={post <- @posts}>{post.title}</li>
    </ul>
    <nav>
      <.link :if={@page > 1} patch={~p"/posts?#{[q: @q, page: @page - 1]}"}>Previous</.link>
      <.link :if={@page < @total_pages} patch={~p"/posts?#{[q: @q, page: @page + 1]}"}>Next</.link>
    </nav>
    """
  end

  defp parse_page(value) do
    case Integer.parse(to_string(value)) do
      {n, _} when n > 0 -> n
      _ -> 1
    end
  end
end
