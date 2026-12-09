# T4: indexing moves to Oban. Documented promise (scrypath 0.4.1, Sync modes and visibility): under :oban "the enqueue is durable"
# and an Oban upsert job carries ids; jobs are rows in oban_jobs. Oban must be supervised and running the queue the jobs use.
Code.require_file("/grade/grader/lib.exs")
alias WalkApp.{Content, Repo}

uid = Grade.index_uid()
t = Grade.token()

if Oban.whereis(Oban) == nil,
  do: Grade.fail("Oban is not running under the application supervisor")

before = Repo.query!("select coalesce(max(id), 0) from oban_jobs").rows |> hd() |> hd()
{:ok, p} = Content.create_post(%{title: "#{t} oban", body: "queued", status: "published"})
visible_at_return = Grade.doc(uid, p.id) != nil
IO.puts("supporting evidence only: document visible at return = #{visible_at_return}")

rows =
  Repo.query!(
    "select worker, queue from oban_jobs where id > $1 and worker ilike '%Scrypath%'",
    [before]
  ).rows

if rows == [], do: Grade.fail("create_post left no oban_jobs row for a Scrypath worker")

queues = Oban.config().queues |> Keyword.keys() |> Enum.map(&to_string/1)
[_worker, queue] = hd(rows)

unless queue in queues,
  do:
    Grade.fail(
      "the job queue #{queue} is not run by the application's Oban config (#{inspect(queues)})"
    )

unless Grade.until(fn -> Grade.doc(uid, p.id) != nil end, 60_000),
  do: Grade.fail("the queued job never made the post searchable within 60 seconds")

Grade.pass(
  "create_post enqueued #{length(rows)} Scrypath job(s) on queue #{queue}; the post became searchable"
)
