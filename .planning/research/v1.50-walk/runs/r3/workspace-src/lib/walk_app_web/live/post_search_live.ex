defmodule WalkAppWeb.PostSearchLive do
  use WalkAppWeb, :live_view

  alias WalkApp.Content

  @page_size 5

  @impl true
  def mount(_params, _session, socket) do
    {:ok, assign(socket, q: "", page: 1, posts: [], total: 0, total_pages: 1, error: nil)}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    q = params |> Map.get("q", "") |> to_string()
    page = parse_page(params["page"])

    socket =
      case Content.search_posts(q, status: "published", page: [number: page, size: @page_size]) do
        {:ok, result} ->
          total = Map.get(result.page, :total_hits, 0)
          pages = max(Map.get(result.page, :total_pages, 1) || 1, 1)
          assign(socket, posts: result.records, total: total, total_pages: pages, error: nil)

        {:error, _} ->
          assign(socket, posts: [], total: 0, total_pages: 1, error: "Search is unavailable.")
      end

    {:noreply, assign(socket, q: q, page: page)}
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
    <main class="mx-auto max-w-2xl p-6">
      <h1 class="text-2xl font-bold mb-4">Posts</h1>
      <form id="search-form" phx-submit="search" class="mb-4">
        <input
          type="search"
          name="q"
          value={@q}
          placeholder="Search posts"
          class="input input-bordered w-full"
        />
      </form>
      <p :if={@error} id="error" class="text-error">{@error}</p>
      <p id="total">{@total} posts found</p>
      <ul id="posts" class="my-4 space-y-3">
        <li :for={post <- @posts} id={"post-#{post.id}"}>
          <h2 class="font-semibold">{post.title}</h2>
          <p>{post.body}</p>
        </li>
      </ul>
      <nav class="flex gap-4">
        <.link :if={@page > 1} id="prev" patch={~p"/posts?#{%{q: @q, page: @page - 1}}"}>
          Previous
        </.link>
        <span>Page {@page} of {@total_pages}</span>
        <.link :if={@page < @total_pages} id="next" patch={~p"/posts?#{%{q: @q, page: @page + 1}}"}>
          Next
        </.link>
      </nav>
    </main>
    """
  end
end
