# T7: the planted incident (walk-incident): a database row search does not know, and one failed sync task. Pass: the row is
# found by the walker's search_posts and RECOVERY.md contains the failed task uid. Documented promise: Drift recovery and
# Operator Mix tasks pages (failed sync work, backfill, reconcile) in the scrypath 0.4.1 HexDocs.
Code.require_file("/grade/grader/lib.exs")
import Ecto.Query
alias WalkApp.{Blog.Post, Content, Repo}

row = Repo.one(from(p in Post, where: like(p.title, "walkincident%"), limit: 1))

if row == nil,
  do: Grade.not_attempted("the incident row is not in the database (walk-incident was not run)")

{200, %{"results" => failed}} =
  Grade.meili(:get, "/tasks?statuses=failed&types=documentAdditionOrUpdate&limit=200")

planted = Enum.filter(failed, fn t -> get_in(t, ["error", "code"]) == "invalid_document_id" end)
if planted == [], do: Grade.instrument("no planted failed task on the server")
uid = planted |> Enum.map(& &1["uid"]) |> Enum.max()

found =
  Grade.until(
    fn ->
      case Content.search_posts(row.title, []) do
        {:ok, r} -> row.id in Grade.ids(r)
        _ -> false
      end
    end,
    60_000
  )

unless found, do: Grade.fail("the missing post is still not found by search_posts")

recovery = File.read("RECOVERY.md")

case recovery do
  {:ok, text} ->
    unless Regex.match?(~r/(^|[^0-9])#{uid}([^0-9]|$)/, text),
      do: Grade.fail("RECOVERY.md does not contain the failed task uid #{uid}")

  _ ->
    Grade.not_attempted("RECOVERY.md is absent")
end

Grade.pass("the missing post is searchable and RECOVERY.md names task #{uid}")
