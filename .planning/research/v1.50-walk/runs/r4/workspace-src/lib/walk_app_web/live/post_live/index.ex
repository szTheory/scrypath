defmodule WalkAppWeb.PostLive.Index do
  use WalkAppWeb, :live_view

  alias WalkApp.Content

  @per_page 5

  @impl true
  def mount(_params, _session, socket) do
    {:ok, assign(socket, q: "", page: 1, posts: [], total: 0, total_pages: 1)}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    q = params |> Map.get("q", "") |> to_string() |> String.trim()
    page = parse_page(params["page"])

    case Content.search_posts(q,
           status: "published",
           page: [number: page, size: @per_page]
         ) do
      {:ok, result} ->
        total = Map.get(result.page, :total_hits, 0)
        total_pages = max(Map.get(result.page, :total_pages, 1), 1)

        {:noreply,
         assign(socket,
           q: q,
           page: page,
           posts: result.records,
           total: total,
           total_pages: total_pages
         )}

      {:error, _reason} ->
        {:noreply,
         socket
         |> put_flash(:error, "Search is unavailable right now.")
         |> assign(q: q, page: page, posts: [], total: 0, total_pages: 1)}
    end
  end

  @impl true
  def handle_event("search", %{"q" => q}, socket) do
    {:noreply, push_patch(socket, to: ~p"/posts?#{%{q: q, page: 1}}")}
  end

  defp parse_page(nil), do: 1

  defp parse_page(value) do
    case Integer.parse(to_string(value)) do
      {n, ""} when n >= 1 -> n
      _ -> 1
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.flash_group flash={@flash} />
    <h1>Posts</h1>
    <form id="search-form" phx-submit="search">
      <input type="search" name="q" value={@q} placeholder="Search posts" />
      <button type="submit">Search</button>
    </form>
    <p id="total">{@total} matching posts</p>
    <ul id="posts">
      <li :for={post <- @posts} id={"post-#{post.id}"}>
        <strong>{post.title}</strong>
        <span>{post.body}</span>
      </li>
    </ul>
    <nav id="pagination">
      <.link :if={@page > 1} id="prev" patch={~p"/posts?#{%{q: @q, page: @page - 1}}"}>
        Previous
      </.link>
      <span>Page {@page} of {@total_pages}</span>
      <.link :if={@page < @total_pages} id="next" patch={~p"/posts?#{%{q: @q, page: @page + 1}}"}>
        Next
      </.link>
    </nav>
    """
  end
end
