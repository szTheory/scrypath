# Operator Mix Tasks

Use the Mix tasks in this guide when you want thin terminal entrypoints over the existing operator APIs on `Scrypath.*`.

The tasks delegate to the same root APIs you can call from code. The diagnosis task keeps the host application stopped; the other tasks start it.

## Shared Runtime Options

The other operator tasks accept these runtime options. Diagnosis accepts no runtime flags and reads host configuration instead:

- `--backend Scrypath.Meilisearch` or `--backend meilisearch`
- `--sync-mode inline|manual|oban`
- `--index-prefix tenant`
- `--meilisearch-url http://127.0.0.1:7700`
- `--meilisearch-api-key KEY`
- `--oban MyApp.Oban`
- `--oban-queue search_sync`
- `--task-history-limit 1000` (how many Meilisearch tasks of each status to read)

The tasks read the Meilisearch URL and API key from `config :scrypath, :defaults`, the same config your app uses (see [Application config](golden-path.md#application-config)). Runtime configuration runs for diagnosis too; if it reads `SCRYPATH_MEILISEARCH_API_KEY`, export that variable in the shell that runs the task. The other tasks start your application and accept `--meilisearch-url` and `--meilisearch-api-key` overrides. Prefer config for the key: a flag lands in your shell history and the process list.

Keep backend-native search under `Scrypath.Meilisearch.*`. The operator tasks are for visibility and recovery, not a second search product surface.

## `mix scrypath.diagnose`

```bash
MIX_QUIET=1 mix scrypath.diagnose MyApp.Post --json
```

Use `MIX_QUIET=1` to suppress Mix build messages before the task loads. The command reads host configuration and starts the HTTP client dependencies, but does not start the host application, Repo or Oban. It owns its terminal process and temporarily captures VM standard error during collection; run it separately, not in a shared VM. It prints one version 0.1 JSON object to stdout and fixed diagnostics to stderr.

| Exit | Meaning |
| --- | --- |
| 0 | Clear: required retained evidence was observed and no work needs attention. |
| 2 | Problem: failed, retrying or pending work was observed. |
| 3 | Incomplete: required evidence is missing or unverified. |
| 1 | Invocation or tool error. |

Errors use the fixed document `{"format":"0.1","outcome":"error","error":"report_unavailable"}` and the fixed stderr diagnostic `scrypath.diagnose: report unavailable`. The command accepts exactly one schema and `--json`; credentials and other arguments are not accepted.

For a release, compile a searchable schema and a fixed wrapper into your application:

```elixir
defmodule MyApp.Post do
  use Ecto.Schema
  use Scrypath, fields: [:title]

  embedded_schema do
    field :title, :string
  end
end
```

```elixir
defmodule MyApp.Incident do
  def run, do: Scrypath.diagnose(MyApp.Post)

  def print do
    {_outcome, json} = run()
    IO.puts(json)
    :ok
  end
end
```

For a fresh evaluation, start only the client applications needed by your configured backend (the default Meilisearch client uses `Application.ensure_all_started(:req)`) before calling the wrapper. Do not start the host application or its workers just to diagnose it:

```bash
bin/my_app eval '{:ok, _} = Application.ensure_all_started(:req); MyApp.Incident.print()'
```

For an already running instance, use its existing applications and configuration:

```bash
bin/my_app rpc 'MyApp.Incident.print()'
```

Both commands call the same fixed wrapper. `run/0` returns the outcome and JSON tuple; `print/0` prints once and returns normally, including for a problem or error. It does not map outcomes to process exits. Unlike the terminal task, the wrapper does not capture host output. The host owns logging and instrumentation, and unrelated process output and configured telemetry handlers are outside the report sanitization boundary.

Check that `format` is `"0.1"` and validate the report shape before using it. Reject unknown formats. For example, `outcome: problem` with an `inspect_failed` check identifies failed work. An `inspect_queue` check alongside `sources.queue.state: unread` means the queue still needs inspection. Use source-qualified IDs to distinguish a backend task from a queue job with the same numeric ID. The other investigation codes are `inspect_retrying`, `inspect_pending` and `inspect_backend`. Treat these as investigation prompts only.

The backend and queue reads are independent, not an atomic snapshot. The report covers only retained history; bounded cuts make counts lower bounds. Missing or unread sources differ from an observed empty source, and an empty backend history does not establish visibility. Prepared-index work is excluded from the live-index diagnosis. A successful retained task does not establish current freshness. A known problem remains visible even when another source is unread.

The report is capped at 32 KiB and includes up to 20 work references per source. Check `details_omitted` before treating those references as exhaustive. The backend reads up to 1,000 tasks per status window. Check `cuts`, `success_cuts` and each count’s `lower_bound` separately. A cut in older success history alone can coexist with a clear verdict.

### Credentials and release access

Use runtime secrets. The packaged check used Meilisearch 1.15 with only `tasks.get` on `scrypath_post`. A key for another index could not read the target task. The live PostgreSQL 16 check used a non-owner login with `CONNECT` on the database, `USAGE` on the `jobs` schema and `SELECT` on `jobs.oban_jobs`. Removing each grant prevented its corresponding read or connection. No sequence or write privileges were needed. Verify the effective grants in your deployment, including inherited and public access. The queue query reads job arguments, so table access can expose more than the report.

The test node ran Oban with queues, plugins, staging and database leadership disabled. Worker nodes need their own operational privileges. Fresh evaluation sees no running Oban instance and reports an unread queue. The test host set `req_options: [retry: false]` to avoid client retry messages in the terminal output. Check your own logging and retry configuration before piping release output into a parser.

Restrict access to the fixed wrapper separately. An account with unrestricted shell or release eval/RPC access can execute arbitrary code with that account’s authority, regardless of the wrapper allowlist. Protect runtime credentials, database read scope, host logs and instrumentation accordingly.

## `mix scrypath.status`

`mix scrypath.status` wraps `Scrypath.sync_status/2`.

```bash
mix scrypath.status MyApp.Blog.Post --backend meilisearch --sync-mode oban --index-prefix tenant
```

Use it when you need a quick read on backend pending work, backend failures, last successful visibility, and queue backlog in `:oban` mode.

The backend lines come from the [Meilisearch task history](sync-modes-and-visibility.md#backend-task-history) of document additions and deletions, read one status at a time. A `Backend history:` line always follows the counts:

- `Backend history: complete` means every such task Meilisearch still retains for the index was read.
- `Backend history: partial (read the newest N tasks of each status)` means older tasks were left out. This is normal on a busy index and does not mean something is wrong.
- A cut list prints its count as `1000+`. When the history is partial but neither the pending nor the failed list was cut, the line ends with `; pending and failed lists are complete`.

In `:oban` mode the queue lines come from `oban_jobs`, read through the running Oban instance (see [what status and failed work read](sync-modes-and-visibility.md#what-status-and-failed-work-read)):

- `Queue observed: yes` is followed by the counts and by `Queue history: complete` or `Queue history: partial`. A cut list prints its count as `500+`.
- `Queue observed: no (<reason>)` means the queue was not read, and every queue value prints as `unknown`. The reasons are `no running Oban instance`, `unsupported Oban engine` and `Oban is not available`.
- A read that fails stops the task with `could not read the Oban queue`.

The task starts your application, including Oban's queue consumers.

## `mix scrypath.failed`

`mix scrypath.failed` wraps `Scrypath.failed_sync_work/2`.

```bash
mix scrypath.failed MyApp.Blog.Post --backend meilisearch --sync-mode oban --index-prefix tenant
```

Use it when you want a stable list of failed or retrying work with a Scrypath-owned id, operation kind, retryability, summarized reason, and **`reason_class=`** on each row.

When there is at least one row, human output includes a compact **`Failed work by class:`** rollup (same taxonomy as `FailedWork.reason_class_counts/1`) above the per-row lines.

```bash
mix scrypath.failed MyApp.Blog.Post --backend meilisearch --sync-mode oban --index-prefix tenant --json
```

**`--json`** prints a single JSON document to stdout (no `Mix` shell framing). Use **`--no-class-summary`** to hide only the rollup header when piping or grepping row lines.

The task always lists the failed Meilisearch tasks, and prints the `Backend history:` line. When only successful, unfinished or cancelled tasks were cut, a partial line ends with `; every failed task was read`. When the failed list itself was cut, the count prints as `Failed work: 1000+` and the class rollup covers the listed rows only.

In `:oban` mode it also prints the `Queue observed:` line, so a list without queued jobs is not mistaken for a clear queue. The JSON document carries the same facts in `backend` and `queue` objects beside `counts`:

```json
"backend": {
  "truncated": true,
  "truncated_lists": []
},
"queue": {
  "observed": false,
  "not_observed_reason": "no_running_instance",
  "truncated": false,
  "truncated_lists": []
}
```

In `:inline` and `:manual` mode the reason is `sync_mode`.

## `mix scrypath.retry`

`mix scrypath.retry` wraps `Scrypath.retry_sync_work/2`.

```bash
mix scrypath.retry MyApp.Blog.Post --id 601 --backend meilisearch --sync-mode oban --index-prefix tenant
```

Retry stays explicit. You must pass a concrete failed-work id. The task does not invent recovery targets or synthesize new retry semantics on its own.

An id is unique only within its source, so a Meilisearch task and an Oban job can share one. The task retries the one row with that id that is retryable. If two retryable rows share the id, it retries nothing and names their sources. When no row matches and the Oban queue was not read, the message says so.

## `mix scrypath.reconcile`

`mix scrypath.reconcile` wraps `Scrypath.reconcile_sync/2`.

```bash
mix scrypath.reconcile MyApp.Blog.Post --backend meilisearch --sync-mode oban --index-prefix tenant
```

By default it is report-first. It prints drift signals, failed-work count, a **`Failed work by class:`** rollup aligned with the same rows, recommended actions, and target-index visibility when a rebuild is in progress. It prints the same `Backend history:` line as `mix scrypath.status`. When older failed or cancelled Meilisearch tasks, or failed or retrying jobs, were left out, the count line reads `Failed work: N+`.

The `Reindex` lines describe the prepared index, `<index>__reindex` unless you pass `--target-index`:

- `Reindex cutover: completed` means it is not newer than the live index. It holds the previous data, or it was never newer than what is live, so promoting it would put older data back. `not_started` means it is newer. On a fresh install the prepared index can read as not newer although it is the only built copy, because a plain `apply_settings/2` or `reindex/2` created the live index after it.
- `Reindex task state:` covers the tasks queued since that index was created. Older history under the same name does not count.
- When either index cannot be read, the report shows the prepared index as not observed: the state reads `pending` while a task is queued and `idle` otherwise.

Recommended actions are retries and a backfill. A reindex is never recommended; while the prepared index has queued work, no backfill is recommended either. Run `Scrypath.reindex/2` from your application when the index settings or document shape changed.

Before you promote a prepared index, by hand or in ScrypathOps:

- Promote only an index prepared by a `cutover?: false` run that returned `{:ok, _}`. ScrypathOps cannot tell a complete prepared index from a partial or empty one.
- Do not promote while a swap may still be queued: after a reindex that timed out on the swap, after a promotion whose wait expired, or while a second operator may be promoting.
- After a run that returned an error, delete `<live>__reindex` before the next attempt.
- On a fresh install, a plain `Scrypath.apply_settings/2` or `Scrypath.reindex/2` after a `cutover?: false` run creates a live index newer than the prepared one, and the next run can delete the prepared index.

See [Before you promote a prepared index](drift-recovery.md#before-you-promote-a-prepared-index).

ScrypathOps blocks promoting a prepared index that is not newer than the live one. With `sync_mode: :oban` it also blocks promotion while the Oban queue was not read, because pending and failed sync jobs are then unknown. `:inline` and `:manual` mode are not affected.

One unread queue does not block: an Oban engine that Scrypath does not read, meaning any engine other than `Oban.Engines.Basic` or `Oban.Engines.Lite`, such as Dolphin (MySQL) or an Oban Pro engine. Promotion stays available there, and the screen says the queue was not checked. Pending and failed sync jobs are unknown, so check your Oban jobs before you promote. The other blocks still apply. ScrypathOps learns the engine from the running Oban instance, so where it runs without that instance, promotion stays blocked.

An API key for reconcile needs `tasks.get` and `indexes.get`, and it must cover `<index>__reindex` as well as the schema's index: a key limited to exact index names needs both names.

To mutate, request one explicit action from the report:

```bash
mix scrypath.reconcile MyApp.Blog.Post --action retry --id 601 --backend meilisearch --sync-mode oban --index-prefix tenant
mix scrypath.reconcile MyApp.Blog.Post --action backfill --repo MyApp.Repo --batch-size 500 --backend meilisearch --sync-mode manual --index-prefix tenant
```

A backfill needs `--repo` (or a configured repo) and `--batch-size`. A missing one stops the task with a message naming it.

That keeps `Scrypath.reconcile_sync/2` honest: it reports first and only mutates when you ask for a concrete action.

## `mix scrypath.settings.hot_apply`

Applies a **live** Meilisearch settings PATCH for one schema. Only `synonyms`, `stop_words`, and `typo_tolerance` are sent; anything else is rejected before HTTP. You must pass **`--ack-live`** on every invocation (explicit acknowledgement of live mutation).

```bash
mix scrypath.settings.hot_apply MyApp.Blog.Post --settings-file operator/stopwords-patch.json --ack-live --meilisearch-url http://127.0.0.1:7700 --index-prefix tenant
```

Tradeoffs and non-goals: see [Relevance tuning](relevance-tuning.md), especially the settings hot-apply section.

## `mix scrypath.index.contract_drift`

Read-only **index contract drift** report for one schema. Delegates to **`Scrypath.index_contract_drift/2`**, which performs a single Meilisearch `get_settings` read and compares declared vs live contract dimensions (fields, filterables, sortables, faceting, and settings families).

```bash
mix scrypath.index.contract_drift MyApp.Blog.Post
mix scrypath.index.contract_drift MyApp.Blog.Post --json
```

**`--json`** prints one JSON document (the `%Scrypath.Operator.IndexContractDrift.Report{}` encoding). Exit codes mirror **`mix scrypath.settings.diff`**: `0` when every dimension matches, `2` when the comparison completes with mismatches, `1` when the comparison cannot be completed. This task does not apply settings, enqueue work, or mutate documents.

## Upgrading from 0.3.21 or earlier

The task history behavior below needs Scrypath 0.4.0 or later.

- **A long task history no longer fails.** Earlier versions returned `{:error, {:task_history_truncated, _}}` from status, failed-work and reconcile calls once an index had more than 1,000 tasks. That error is gone, and the calls succeed.
- **`task_history_limit` is now per status.** It keeps the newest N tasks of each status (default 1,000), not N tasks in total.
- **Results say when they are partial.** `status.backend` has `truncated?` and `truncated_lists`, and the detailed failed-work result has a `backend` map with the same two keys. The plain failed list carries no marker. Mix tasks add a `Backend history:` line, print a cut count as `1000+`, and `mix scrypath.failed --json` adds a `backend` object. `mix scrypath.reconcile` prints `Failed work: N+` in place of `Failed work count:` when a failed list was cut.
- **New error for hidden history.** An API key that cannot see the index's task history now returns `{:error, {:task_history_not_visible, %{index_uid: uid}}}`. Earlier versions showed an empty history. Give the key the schema's index, and for reconcile also `<index>__reindex`, or an index pattern that covers both.
- **Reconcile compares index ages.** `Reindex cutover: completed` now means the prepared index is not newer than the live one, old task history no longer marks a new prepared index failed, and reconcile needs `indexes.get`.
- **Reconcile no longer recommends a reindex.** Asking for it with `--action` fails with `no reindex action is available for this report`. The reindex changes are in [Drift recovery](drift-recovery.md#upgrading-from-0-3-21-or-earlier).

The queue changes in the same release are in [Sync modes and visibility](sync-modes-and-visibility.md#what-status-and-failed-work-read).

## `mix scrypath_ops.saved_searches.validate` (source checkout only, from `scrypath_ops/`; not in the Hex package)

Validates each eligible **`*.json`** file in a single directory using **`ScrypathOps.SavedSearches.V1.validate/1`**. Run it from the **`scrypath_ops`** application directory of a source checkout (not the monorepo root **`mix`** project); the task is not in the Hex package.

```bash
cd scrypath_ops
mix scrypath_ops.saved_searches.validate examples/saved_searches
```

Use it when you touch exported saved-search JSON, examples or fixtures that live under **`scrypath_ops`**, or before importing files into the operator UI. It does not start Meilisearch.
