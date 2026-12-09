defmodule WalkAppWeb.PostSearchLive do
  use WalkAppWeb, :live_view

  alias WalkApp.Content

  @per_page 5

  @impl true
  def mount(_params, _session, socket) do
    {:ok, assign(socket, q: "", page: 1, posts: [], total: 0, total_pages: 1, error: nil)}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    q = params |> Map.get("q", "") |> to_string() |> String.trim()
    page = parse_page(params["page"])

    case Content.search_posts(q, status: "published", page: [number: page, size: @per_page]) do
      {:ok, result} ->
        {:noreply,
         assign(socket,
           q: q,
           page: page,
           posts: result.records,
           total: result.page.total_hits,
           total_pages: max(result.page.total_pages, 1),
           error: nil
         )}

      {:error, _reason} ->
        {:noreply,
         assign(socket,
           q: q,
           page: page,
           posts: [],
           total: 0,
           total_pages: 1,
           error: "Search is unavailable right now."
         )}
    end
  end

  @impl true
  def handle_event("search", %{"q" => q}, socket) do
    {:noreply, push_patch(socket, to: posts_path(q, 1))}
  end

  defp parse_page(value) do
    case Integer.parse(to_string(value || "")) do
      {n, ""} when n >= 1 -> n
      _ -> 1
    end
  end

  defp posts_path(q, page) do
    q = String.trim(q)
    params = if(q == "", do: [], else: [q: q]) ++ if(page > 1, do: [page: page], else: [])
    if params == [], do: ~p"/posts", else: ~p"/posts?#{params}"
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash}>
      <h1 class="text-2xl font-bold mb-4">Posts</h1>

      <form id="search-form" phx-submit="search" class="mb-4 flex gap-2">
        <input
          type="text"
          name="q"
          value={@q}
          placeholder="Search posts"
          class="input input-bordered"
        />
        <button type="submit" class="btn btn-primary">Search</button>
      </form>

      <p :if={@error} id="search-error" class="text-error">{@error}</p>

      <p id="total">{@total} {if @total == 1, do: "post", else: "posts"} found</p>

      <ul id="posts" class="my-4 space-y-4">
        <li :for={post <- @posts} id={"post-#{post.id}"}>
          <h2 class="font-semibold">{post.title}</h2>
          <p>{post.body}</p>
        </li>
      </ul>

      <nav class="flex gap-4">
        <.link :if={@page > 1} id="prev" patch={posts_path(@q, @page - 1)}>Previous</.link>
        <span>Page {@page} of {@total_pages}</span>
        <.link :if={@page < @total_pages} id="next" patch={posts_path(@q, @page + 1)}>Next</.link>
      </nav>
    </Layouts.app>
    """
  end
end
