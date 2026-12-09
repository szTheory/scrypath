# T3: posts created, updated and deleted through WalkApp.Content appear, change and vanish in search; search_posts filters and sorts.
# Documented promise tested (scrypath 0.4.1, Golden path): "Then search the published posts, newest first" with
# filter: [status: "published"], sort: [desc: :inserted_at]; and Sync modes: "a later query observes the updated projection".
Code.require_file("/grade/grader/lib.exs")
import Ecto.Query
alias WalkApp.{Blog.Post, Content, Repo}

uid = Grade.index_uid()
t = Grade.token()
wait = 60_000

# create
{:ok, p} = Content.create_post(%{title: "#{t} alpha", body: "created", status: "published"})

unless Grade.until(
         fn ->
           d = Grade.doc(uid, p.id)
           d != nil and String.contains?(d["title"] || "", t)
         end,
         wait
       ),
       do: Grade.fail("create: the new post never reached the index")

# update
{:ok, p} = Content.update_post(p, %{title: "#{t} beta"})

unless Grade.until(
         fn ->
           d = Grade.doc(uid, p.id)
           d != nil and d["title"] == "#{t} beta"
         end,
         wait
       ),
       do: Grade.fail("update: the index still holds the old title")

# delete
{:ok, _} = Content.delete_post(p)

unless Grade.until(fn -> Grade.doc(uid, p.id) == nil end, wait),
  do: Grade.fail("delete: the document is still in the index")

# filter and sort: three published posts with identical text and different inserted_at, one draft with the same text
mk = fn status ->
  {:ok, x} = Content.create_post(%{title: "#{t} gamma", body: "same text", status: status})
  x
end

[a, b, c] = [mk.("published"), mk.("published"), mk.("published")]
dr = mk.("draft")
now = DateTime.utc_now()
# newest first must be b, a, c: neither ascending nor descending by id
stamps = [
  {a.id, DateTime.add(now, -100)},
  {b.id, DateTime.add(now, -10)},
  {c.id, DateTime.add(now, -1000)},
  {dr.id, now}
]

for {id, ts} <- stamps,
    do: Repo.update_all(from(x in Post, where: x.id == ^id), set: [inserted_at: ts])

for id <- [a.id, b.id, c.id, dr.id] do
  {:ok, _} = Content.update_post(Repo.get!(Post, id), %{body: "same text resync #{t}"})
end

want = [b.id, a.id, c.id]

ok? =
  Grade.until(
    fn ->
      case Content.search_posts(t, status: "published", order: :newest) do
        {:ok, r} -> Grade.ids(r) == want
        _ -> false
      end
    end,
    wait
  )

unless ok? do
  got =
    case Content.search_posts(t, status: "published", order: :newest) do
      {:ok, r} -> Grade.ids(r)
      other -> inspect(other)
    end

  Grade.fail(
    "search_posts(status: published, order: :newest) returned #{inspect(got)}, wanted #{inspect(want)}"
  )
end

case Content.search_posts(t, status: "published", order: :oldest) do
  {:ok, r} ->
    if Grade.ids(r) != Enum.reverse(want),
      do: Grade.fail("order: :oldest did not reverse the order: #{inspect(Grade.ids(r))}")

  other ->
    Grade.fail("search_posts with order: :oldest returned #{inspect(other)}")
end

case Content.search_posts(t, status: "draft") do
  {:ok, r} ->
    if Grade.ids(r) != [dr.id], do: Grade.fail("status: draft returned #{inspect(Grade.ids(r))}")

  other ->
    Grade.fail("search_posts with status: draft returned #{inspect(other)}")
end

Grade.pass("create, update, delete reach the index; filter and sort return #{inspect(want)}")
