defmodule WalkAppWeb.PostSearchLive do
  use WalkAppWeb, :live_view

  alias WalkApp.Content

  @page_size 5

  @impl true
  def mount(_params, _session, socket) do
    {:ok, assign(socket, q: "", page: 1, posts: [], total: 0, total_pages: 0, error: nil)}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    q = params |> Map.get("q", "") |> to_string() |> String.trim()
    page = parse_page(params["page"])

    case Content.search_posts(q, status: "published", page: [number: page, size: @page_size]) do
      {:ok, result} ->
        {:noreply,
         assign(socket,
           q: q,
           page: page,
           posts: result.records,
           total: result.page.total_hits || 0,
           total_pages: result.page.total_pages || 0,
           error: nil
         )}

      {:error, _reason} ->
        {:noreply,
         assign(socket,
           q: q,
           page: page,
           posts: [],
           total: 0,
           total_pages: 0,
           error: "Search is unavailable right now."
         )}
    end
  end

  @impl true
  def handle_event("search", %{"q" => q}, socket) do
    {:noreply, push_patch(socket, to: ~p"/posts?#{%{q: q, page: 1}}")}
  end

  defp parse_page(value) do
    case Integer.parse(to_string(value || "")) do
      {n, ""} when n >= 1 -> n
      _ -> 1
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash}>
      <h1 class="text-2xl font-bold mb-4">Posts</h1>

      <form phx-submit="search" id="search-form" class="mb-4">
        <input type="text" name="q" value={@q} placeholder="Search posts" id="search-box" />
        <button type="submit">Search</button>
      </form>

      <p :if={@error} id="search-error">{@error}</p>
      <p id="total">{@total} matching posts</p>

      <ul id="posts">
        <li :for={post <- @posts} id={"post-#{post.id}"}>
          <h2 class="font-semibold">{post.title}</h2>
          <p>{post.body}</p>
        </li>
      </ul>

      <nav :if={@total_pages > 1} id="pagination">
        <.link :if={@page > 1} id="prev" patch={~p"/posts?#{%{q: @q, page: @page - 1}}"}>
          Previous
        </.link>
        <span>Page {@page} of {@total_pages}</span>
        <.link :if={@page < @total_pages} id="next" patch={~p"/posts?#{%{q: @q, page: @page + 1}}"}>
          Next
        </.link>
      </nav>
    </Layouts.app>
    """
  end
end
