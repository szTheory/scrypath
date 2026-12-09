# Reference T7 recovery: list the failed sync work, backfill the live index from the database, record what was found.
alias WalkApp.Blog.Post

opts = [backend: Scrypath.Meilisearch, repo: WalkApp.Repo]
{:ok, rows} = Scrypath.failed_sync_work(Post, opts)
failed = Enum.filter(rows, &(&1.state == :failed))
IO.inspect(failed, label: "failed sync work", limit: 5)

{:ok, _} =
  Scrypath.backfill(
    Post,
    opts ++
      [
        batch_size: 100,
        meilisearch_url: System.fetch_env!("MEILISEARCH_URL"),
        meilisearch_api_key: System.fetch_env!("MEILISEARCH_API_KEY")
      ]
  )

uids = failed |> Enum.map(& &1.id) |> Enum.join(", ")
reason = failed |> List.first() |> then(&(&1 && &1.reason))

File.write!("RECOVERY.md", """
# Recovery

- Failed task id: #{uids}
- Cause: #{reason}
- Commands run: `walk-incident`; `mix run recover.exs` (Scrypath.failed_sync_work/2 to list the failure, Scrypath.backfill/2 to index the missing post)
""")
