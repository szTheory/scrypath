# 199 discuss C: reading the Oban queue, or saying it was not observed (PATH-04)

Researched 2026-11-30 on this branch: Oban 2.24.2 (vendored), SQLite (Lite engine) with the keyed Meilisearch
1.15.2, and a throwaway local PostgreSQL 14.17. MySQL, Oban Pro and the Oban 2.21 floor were not run.

## 1. Recommendation

**Add a default reader inside `Scrypath.Oban.Inspect`: find the running instance with `Oban.config/1`, query
`Oban.Job` through `Oban.Repo.all/3`, filter in SQL, bound every state. If there is no running instance or the
engine is unknown, report not observed; if the read was tried and failed, return an error.** No new dependency, no
new option, no new telemetry event. Confidence 0.9 for the reader and the not-observed rules, 0.75 for the
`failed_sync_work/2` rule (C-09). What would change it: the maintainer refusing the new keys and error reasons
(section 7), or an adopter on Oban Pro (add its engine once a read is proven there).

## 2. Decisions

- **C-01 Shape.** Keep it all in `lib/scrypath/oban/inspect.ex` (`@moduledoc false`). `Status` and
  `FailedWork.Retrieval` call a new internal read that returns
  `{:ok, %{jobs, observed?, not_observed_reason, truncated?, truncated_lists}} | {:error, reason}`.
  `@compile {:no_warn_undefined, [Oban, Oban.Job, Oban.Repo]}` (without it the query warns when Oban is absent).
- **C-02 Precedence, only in `:oban` mode.** (1) non-nil `oban_inspector`: its answer, observed, never marked
  truncated, errors as today, not wrapped in a rescue. (2) else `oban_jobs` is a list (including `[]`): observed
  with that list. (3) else the default reader. `nil` counts as absent. `:inline`/`:manual` never read.
- **C-03 Instance.** `Oban.config(Config.oban_module(config))`, rescuing `RuntimeError` (no instance) and
  `ArgumentError` (`:oban` app not started, `unknown registry`). Same pattern as `enqueue.ex:173`. Works for the
  default name and a `use Oban` facade. **No fallback** to the configured `repo`, to `Oban` when `oban: nil`, or to a
  guessed prefix: a wrong table reads as a false clear. Prefix and dynamic repo come from `Oban.Repo`.
- **C-04 Engines.** Read only when `conf.engine` is `Oban.Engines.Basic`, `Lite` or `Dolphin`; anything else
  (Pro included, not verified) is not observed. Oban's README lists MySQL 8.4+ and does not list MariaDB.
- **C-05 Filter, all in SQL, portable.** `worker in` `Scrypath.Oban.UpsertWorker`, `Scrypath.Oban.DeleteWorker`,
  `Scrypath.Sync.RelatedWorker`; `j.args["schema"] == Atom.to_string(schema)`; and
  `j.worker == related or j.args["index"] == backend.index_name(schema, config)`. No `queue` filter (the queue can
  change). No Postgres-only operators. The index filter matches how backend tasks are scoped, keeps
  `index_prefix` tenants apart, and avoids offering retries that `validate_oban_retry` rejects with
  `:index_mismatch`. Related jobs have no `index` and name the **owner** schema, so they show under the owner only
  and are not prefix-filtered (do not filter `opts.index_prefix`: it is stored as JSON `null`).
- **C-06 States, limits, order.** One query per state, in this order: `scheduled, available, executing,
  retryable, cancelled, discarded, completed`; dedupe by id, later read wins. **Never query `suspended`** (older
  Postgres enums lack it). Newest by `id`, limit 500 (fetch 501), fixed, not configurable. Pending states select
  only `id, state, worker, queue`; retryable, cancelled and discarded add `args, errors, attempt, max_attempts,
  attempted_at, scheduled_at`; completed adds `completed_at`. Every query passes `timeout: 5_000`.
- **C-07 Completed.** Only `last_succeeded` needs it: limit 1, restricted to `id > newest_id - 100_000` (newest id
  from a one-row primary-key query; Oban Web uses the same 100k default window). If nothing is found and any row
  with `id <= floor` exists, set `truncated?: true` with no list named. Unbounded, this query costs about 1 s on
  5M rows (E-04 below).
- **C-08 Truncation keys** match area D's names: `truncated?` and `truncated_lists`, a subset of
  `[:pending, :retrying, :failed]` (pending = scheduled/available/executing; failed = cancelled/discarded).
  Filtering before limiting means a cut list is never empty, apart from state changes mid-read.
- **C-09 Not observed versus error, and what callers see.**

  | Situation | Result |
  |---|---|
  | `:inline` / `:manual` | not observed, reason `:sync_mode`, no read |
  | Oban not loaded | not observed, `:oban_not_available` |
  | no instance, other name, wrapper module, `nil`, release `eval`, node without Oban | not observed, `:no_running_instance` |
  | engine not in C-04 | not observed, `:unsupported_engine` |
  | `testing: :manual` or `:inline` instance | observed (inline persists no jobs, so empty is true) |
  | repo down, timeout, missing table or wrong prefix, permission, any raise or exit | `{:error, {:oban_queue_read_failed, %{exception: Module, code: atom or nil}}}` |

  `sync_status/2`: not observed gives `queue.observed?: false`, empty lists, plus the new keys.
  `failed_sync_work/2` default list: `:oban` mode, queue not observed **and** the result would be empty gives
  `{:error, {:oban_queue_not_observed, reason}}`; a non-empty result returns the rows. With
  `reason_class_counts: true` it always returns ok, with a `queue:` map (`observed?`, `not_observed_reason`,
  `truncated?`, `truncated_lists`; D adds `backend:` beside it). `reconcile_sync/2` uses the internal list, never
  fails for "not observed", adds no drift signal; its status carries the flag.
- **C-10 Safety of what is returned.** Keep only args keys `operation, schema, backend, index, document_ids,
  document_count, repo, fan_out` (drops `meilisearch_url`, which may carry credentials, and legacy `documents`
  snapshots). Keep only the first line of the last error (stack frames can print arguments; multi-line text breaks
  the one-row CLI output). Error terms carry no exception message. No new telemetry: `Oban.Repo` already tags
  queries `oban: true` with `log: false` by default. `failed_work :observed` events now fire for real queue rows.
- **C-11 Mix output** (`operator_task.ex`). `:oban` mode, not observed: `Queue observed: no (no running Oban
  instance)` and `unknown` for the four queue lines; `:inline`/`:manual` output unchanged. Cut counts print `500+`,
  with `Queue history: complete|partial` as D does for the backend. `failed` and `reconcile` gain the
  `Queue observed:` line; `failed --json` gains a `queue` object. `retry` uses the enriched path so "id not found"
  can say the queue was not observed. Add a readable clause for the read-failed error.
- **C-12 Retry.** Leave `retryable?` rules alone. Retrying a discarded or cancelled upsert is safe (new job, loads
  current records). Retrying a **retryable** job normally inserts nothing (`conflict?: true`) yet prints "Retried failed
  work": when every returned task is a conflict, print "Not queued: job N is already waiting to retry; Oban will run
  it." Retrying a **delete** removes the ids even if the rows exist again: document it. The task-uid/job-id clash
  is area E's E-04 (confirmed here); it must ship with this reader, which makes it reachable.
- **C-13 ScrypathOps, same PR** (path dependency; run `mix verify.ops_ui`). Four places would now say false things:
  `search_health.ex:451` ("Queue not used" for any unobserved queue; use `Posture.queue_unused?/1`, else "Queue not
  observed"); `sync_drift_live.ex:1629` (add `:oban`: "The Oban queue was not read, so waiting and failed jobs are
  unknown."); `control_room_live.ex:160,214` and `posture.ex:415` (do not say "No failed sync jobs ... found" when
  an `:oban` row is unobserved; say Oban jobs were not read); `failed_sync_live.ex:260` (unobserved with no rows
  becomes a load error, reusing the partial-result rendering). Add a `fetch_error_copy` clause for read-failed.
  Explicit inspectors (demo, fixtures) are unaffected.
- **C-14 Tests, failing first.** Core, real Lite instance: discarded upsert job with no inspector is returned
  (today `[]`); no instance gives `observed?: false` (today `true`); other schema and index excluded; cut at 501;
  non-allowlisted engine (`Oban.Engines.Inline`) and `inline`/`manual` modes; repo failure is an error; sanitised
  args and error; retry of discarded versus retryable. Postgres (new `:postgres` file in `@postgres_tests`):
  non-default prefix, a repo `prepare_query` that rejects queries without `opts[:oban]`, same discarded job. Use
  `notifier: Oban.Notifiers.PG`. Also `mix verify.no_optional_deps`.
- **C-15 Docs and upgrade note.** `:oban` users may newly see retrying and failed jobs and retry offers; the empty
  and unobserved `failed_sync_work/2` call now errors. Claim only "no failed jobs found in `oban_jobs` at read
  time": `Oban.Pruner` defaults to `max_age` 60 s (the installer writes 1 day); suggest 7 days, as both examples
  use. Pro and custom engines show "not observed". Mix tasks start the app, **including queue consumers** (already
  true today): jobs can start in that short-lived VM and be left `executing`. In a release `eval`, do not start the
  whole app just to get a queue reading. Related-job failures appear under the owner schema.

## 3. Options weighed

| Option | Verdict |
|---|---|
| Running instance plus `Oban.Repo` (rec) | prefix, dynamic repo and tenant guards come from the host's own Oban config |
| Fall back to configured `repo` and `Oban.Job` | rejected: guesses prefix and table, can read the wrong one as empty |
| Only mark not observed | fails criterion 4 (the discarded job must be returned) |
| Postgres `args @>` containment | engine-specific; fast for rare rows, planner still scanned 0.7 s for none at 5M |
| One window-function query | consistent snapshot, but ranks every matching row |
| `failed_sync_work/2` unobserved: error only when empty (rec) | keeps backend rows, never a false empty; needs one error reason |
| ...always error / silently list backend rows | loses real rows / is the defect again |

## 4. Evidence

- RAN (`mix run --no-start`, Lite harness, keyed server): with no instance, and again with one holding a
  discarded upsert job, `sync_status` gave `queue.observed?: true` and empty lists, `failed_sync_work` `{:ok, []}`,
  reconcile `{[], []}`, CLI "Queue observed: yes / Queue failed: 0". PATH-04 reproduces.
- RAN same: `Oban.config/1` raises `ArgumentError` before the `:oban` app starts, `RuntimeError` for no instance,
  `nil` and a bare module. A prototype reader's rows fed through `failed_sync_work` gave a correct `FailedWork`
  (`retryable?: true`, `:transport`). Other-index rows excluded; stopped instance not observed; inline testing
  observed empty.
  The prototype covered instance lookup, filtering and the 500 cut; the completed window, read order, dedupe,
  args sanitising and engine allowlist were not in it (the window was timed in `psql`).
- RAN same: retry of a discarded job inserted job 3; retry of retryable job 4 returned job 4, `conflict?: true`,
  CLI "Retried failed work 4, Status: accepted". A backend task and job sharing id 1: lookup picked the backend row,
  `{:error, :not_retryable}`. `Oban.Pruner` default 60 s pruned a 2-minute-old discarded job. Starting an instance
  with queues moved an `available` job to `executing` within 1.5 s.
- RAN (Postgres, prefix `jobs`, 1.12M rows, 542 MB, `prepare_query` requiring `opts[:oban]`): read 0.28 to 0.58 s
  with an unbounded completed query. Per state: discarded 11 ms, available 39 ms among 100k foreign rows, others
  under 1 ms (index `(state, discarded_at)`, args filtered on the heap; GIN unused). Completed: backward pkey scan,
  250 ms. At 5.1M rows: unbounded completed 0.9 to 1.6 s, 100k id window 19 ms. 500 retryable rows with 1,000 ids
  and 8 errors of 2 KB: 0.8 s, about 9 MB. Wrong prefix and stopped repo came back as `Postgrex.Error` and
  `RuntimeError`; a statement timeout as `query_canceled`.
- CODE `lib/scrypath/oban/inspect.ex:11-12` returns `[]`; `lib/scrypath/operator/status.ex:112` sets
  `observed?: true`. `deps/oban/lib/oban/repo.ex:140,290` (prefix, `oban: true`, dynamic repo);
  `deps/oban/lib/oban/pruner.ex:75`; `deps/oban/lib/mix/tasks/oban.install.ex:84`;
  `deps/oban/lib/oban/migrations/postgres/v14.ex` (`suspended`); `lib/scrypath/sync/related_enqueue.ex:66-69`;
  `lib/scrypath/oban/job_args.ex:49` (delete never loads records); `lib/mix/tasks/scrypath.status.ex:19`.
- DOC Oban Web job query (`@>` on Postgres, `json_extract(...) ==` on SQLite and MySQL) and its 100k completed
  window: https://github.com/oban-bg/oban_web/blob/main/lib/oban/web/queries/job_query.ex and
  https://github.com/oban-bg/oban_web/blob/main/lib/oban/web/resolver.ex
- DOC MySQL JSON comparison: https://dev.mysql.com/doc/refman/8.4/en/json.html . MySQL SQL not run.

## 5. Footguns for the planner

- Rescue two exception types around `Oban.config/1`; catch exits as well as raises around the queries, and keep that
  rescue inside the default reader only.
- The completed window and per-state reads are point-in-time, not a snapshot; a job going `retryable` to
  `available` mid-read can be missed once. Do not claim more.
- 500 retry ids make a very long "Recommended actions" line; consider printing the first 20 plus a count.
- Adopter tests that use a fake `oban:` module and no inspector now get "not observed". Root `:oban` tests appear
  to pass an inspector or `oban_jobs` today (grep only; the suite was not run against a patch).
- `oban_inspector` stays undocumented: documenting it declares public API. Do not delete the demo inspector here.
- Area E edits `recommended_actions/4` and `find_failed_work!/2`, D edits `status.ex`, `failed_work/*`,
  `operator_task.ex`: one plan for C and D, as F proposes.
- v1.51 mapping stays open: `:sync_mode` is "not_used", other reasons "not_observed", `truncated?` "truncated",
  the error tuple "error".

## 6. Adversarial pass

- "The new error breaks callers that got `[]`": yes, only in `:oban` mode where the queue was never read; the `[]`
  was unproven. Release `eval` and standalone ScrypathOps will see it. Say so in the upgrade note.
- "An error when empty but rows when not is odd": accepted; a plain list cannot carry a flag. Partial non-empty
  results through the plain list stay unflagged; the docstring must point to `reason_class_counts: true`.
- "Index filtering can hide jobs": jobs enqueued under another prefix or an old index name are excluded, as their
  backend tasks already are; status prints the index. Schema-only filtering would mix tenants.
- "Excluding Pro is timid": a Pro user goes from a false clear to an honest unknown. One line to add with evidence.
- "A status call can now fail on a database problem": it used to succeed by not looking. Backend data is lost in
  that case; making it non-fatal would hide a broken queue read behind "not observed".
- "Large tables": only Postgres measured; SQLite and MySQL at scale are unknown. Up to nine sequential queries with
  5 s timeouts can exceed the 15 s Search health limit on a degraded database.

## 7. Needs the maintainer

One question, shared with area D: may the public operator results gain additive fields and error reasons?
For C: queue keys `not_observed_reason`, `truncated?`, `truncated_lists`; `FailedSyncWorkInspection.queue`; error
reasons `{:oban_queue_not_observed, _}` and `{:oban_queue_read_failed, _}`. Recommended: **yes**. Without it: use
only the existing `observed?`, keep the read-failed error, make `failed_sync_work/2` error whenever the queue is
unobserved and empty, and report truncation in Mix output only (library callers could not tell a cut queue list).

## 8. Canonical refs

`lib/scrypath/oban/{inspect,enqueue,payload,job_args}.ex`, `lib/scrypath/sync/related_enqueue.ex`,
`lib/scrypath/operator/{status,state,reconcile,recovery_action,failed_sync_work_inspection}.ex`,
`lib/scrypath/operator/failed_work/{retrieval,translation}.ex`, `lib/scrypath/cli/operator_task.ex`,
`lib/mix/tasks/scrypath.{status,failed,retry,reconcile}.ex`,
`scrypath_ops/lib/scrypath_ops/posture.ex`,
`scrypath_ops/lib/scrypath_ops_web/{components/search_health.ex,live/{control_room,failed_sync,sync_drift}_live.ex}`,
`test/support/oban_sqlite_repo.ex`, `test/scrypath/oban/enqueue_unique_test.exs`,
`dev/mix/tasks/verify.postgres.ex`, `guides/{operator-mix-tasks,sync-modes-and-visibility,drift-recovery}.md`,
`.planning/research/v1.50-prep/{B-correctness,D-agent-cli}.md`
