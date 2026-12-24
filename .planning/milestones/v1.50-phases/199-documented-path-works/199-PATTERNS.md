# Phase 199: Documented path works - Pattern Map

**Mapped:** 2026-11-30
**Files analyzed:** 35 rows (new and modified; siblings that share one analog are grouped)
**Analogs found:** 35 / 35 have an analog; 5 techniques inside them do not (see "No Analog Found")

Every analog path below printed under `git ls-files`. The top-level `scrypath-0.3.*/` directories are
gitignored release copies: never read or copy from them.

Change points and line anchors per plan are in `199-RESEARCH.md`, "Code anchors by plan". This file does
not repeat them. It says what to copy from, and where an analog would mislead.

Plan numbers below follow the five plans of CONTEXT D-53: 01 documented path, 02 Oban queue reading, 03 long
task history, 04 reindex, promotion and ids, 05 close and release. Research and older notes use the earlier
three-plan numbering (their 02 is now 02 or 03 by topic, their 03 is now 04).

## Read these first (traps carried by the analogs)

1. `test/test_helper.exs` requires `test/support/**/*.ex` in path order. `guides.ex` sorts before
   `release/snippet_parity.ex`, so `guides.ex` needs its own `Code.require_file` (as
   `test/support/release/install_line.ex:4-5` does).
2. The real-Oban facade module is defined inside `test/scrypath/oban/enqueue_unique_test.exs:1-5`, not in
   `test/support`. A new test must define its own facade under another name, or move it to support.
3. The only real queue query in the repo (the demo inspector) filters by queue and uses a Postgres-only
   fragment. D-21 forbids both. Copy its returned map shape only.
4. Screen condition words are a closed set (`scrypath_ops/lib/scrypath_ops_web/components/ops_ui.ex:539-546`:
   `Not observed`, `Not checked`, `Queue not used`, `Unavailable`). An unread queue uses `Not observed`;
   do not add a word.
5. Three stories, one copy-catalog render and several tests use the history stress scenario as their only
   "load error" state. When it starts returning ok, the new unreadable-backend scenario has to take over
   those roles (list under the fixtures entry).

## File Classification

| New/Modified File | Plan | Role | Data Flow | Closest Analog | Match |
|---|---|---|---|---|---|
| `test/support/guides.ex` (new) | 01 | utility (test) | transform | `test/support/release/snippet_parity.ex` | role-match |
| `test/scrypath/guide_path_live_test.exs` (new) | 01 | test (live) | request-response | `test/scrypath/live_meilisearch_verification_test.exs` | role-match |
| `test/release/guide_path_contract_test.exs` (new) | 01 | test (contract) | file-I/O | `test/release/snippet_parity_contract_test.exs` | exact |
| `test/scrypath/apply_settings_test.exs` (new) | 01 | test | request-response | `test/scrypath/meilisearch_test.exs`, `test/scrypath/mix_tasks/operator_tasks_test.exs` | role-match |
| `test/release/mix_task_reference_contract_test.exs` (new) | 01 | test (contract) | file-I/O | `test/release/shipped_docs_contract_test.exs` | exact |
| `test/release/integration_list_contract_test.exs` (new) | 01 | test (contract) | file-I/O | `test/release/install_line_contract_test.exs`, `test/support/repo_tooling.ex` | role-match |
| `test/support/meilisearch_integration.ex` | 01 | utility (test) | request-response | itself (`request/2`) | self |
| `lib/scrypath.ex` + ensure-index helper in `lib/scrypath/meilisearch.ex`, `meilisearch/index_management.ex` | 01 | service | request-response | `lib/scrypath/reindex.ex`, `meilisearch/settings.ex` hot apply | exact |
| `lib/scrypath/meilisearch/client.ex` (`get_index`; 04: `delete_index`, upsert key) | 01, 04 | service (HTTP) | request-response | `get_settings/2` in the same file | exact |
| `lib/scrypath/meilisearch/settings.ex` | 01 | service | transform | filterable merge in the same file | exact |
| `lib/scrypath/operator/index_contract_drift.ex` | 01 | service | transform | `compare_filterable` / `compare_sortable` | exact |
| `lib/mix/tasks/scrypath.settings.diff.ex`, `lib/scrypath/options.ex` (doc) | 01 | CLI, config | transform | itself; pin in `test/mix/tasks/scrypath_settings_diff_test.exs` | self |
| guides, `README.md`, example `Post`, `fixtures/.../applied_settings.ex` | 01 | docs, fixture | file-I/O | existing fences + `SnippetParity.check/3` | self |
| `dev/mix/tasks/verify.meilisearch_smoke.ex` (01, 04), `verify.postgres.ex` (02) | 01, 02, 04 | config | batch | their own curated lists | self |
| `lib/scrypath/oban/inspect.ex` | 02 | service | CRUD (bounded read) | demo inspector + `oban/enqueue.ex` | role-match |
| `test/scrypath/oban/inspect_test.exs` (new) | 02 | test | CRUD | `test/scrypath/oban/enqueue_unique_test.exs` | exact |
| `test/scrypath/oban/inspect_postgres_test.exs` (new) | 02 | test | CRUD | `loader_backfill_postgres_test.exs` + `loader_backfill_cases.ex` | role-match |
| `lib/scrypath/meilisearch/tasks.ex` (windowed read) | 03 | service | batch (paged read) | `list_task_pages` in the same file | exact |
| `lib/scrypath/operator.ex`, `operator/{status,failed_work,failed_sync_work_inspection}.ex`, `failed_work/retrieval.ex` | 02, 03 | model, service | request-response | themselves | self |
| `lib/scrypath/cli/operator_task.ex` (02, 03), `mix/tasks/scrypath.{failed,retry}.ex` (02) | 02, 03 | CLI | request-response | existing renderers and JSON map | self |
| `fixtures/.../{fake_meilisearch_client,logistify,scenarios}.ex` (fake client also 04: `get_index`) | 03, 04 | test fixture | request-response | existing stress scenario and fake | self |
| `scrypath_ops` `posture.ex`, `search_health.ex` (also 03), `control_room_live.ex`, `failed_sync_live.ex`, `sync_drift_live.ex` (also 04) | 02, 03, 04 | component | request-response | in-file and sibling branches | exact |
| `scrypath_ops` stories (03), `test/support/copy_surfaces.ex` and `copy_rules.json` (02, 03, 04), screen and fixture tests | 02, 03, 04 | test, story | transform | `storybook/areas/health_schema_row.story.exs` | exact |
| core operator tests (`tasks`, `status`, `failed_work`, `reconcile`, `operator_tasks`) | 02, 03, 04 | test | request-response | their inline fake clients | self |
| `test/scrypath/live_operator_verification_test.exs` | 03 | test (live) | batch | itself | self |
| `lib/scrypath/reindex.ex` | 04 | service | batch (workflow) | its own `with` chain | self |
| stateful fake index client, `test/support/stateful_index_client.ex` | 04 | test | event-driven | `meilisearch/tasks_test.exs` `SequencedClient`, `reindex_test.exs` `RecordingTaskClient` | role-match |
| `get_index` / `delete_index` fake additions (list in research) | 04 | test | request-response | `StubMeilisearch` in `loader_backfill_fixtures.ex` | exact |
| `lib/scrypath/operator/reconcile.ex` | 03, 04 | service | request-response | itself | self |
| `scrypath_ops/.../promotion_eligibility.ex`, promotion copy, `help_live.ex` | 04 | service, component | request-response | existing `cond` and reason clauses | exact |
| `examples/scrypath_ecommerce/.../e2e_recovery.ex` | 04 | utility (demo) | request-response | `ensure_index_settings!` in the same file | self |
| `test/scrypath/meilisearch_test.exs` (primary key) | 04 | test | request-response | `Req.Test` stub in the same file | exact |
| `199-REPRO.md`, `199-FINDINGS.md` | all | record | file-I/O | `.planning/milestones/v1.49-phases/196-fixtures-and-three-adopters/196-FINDINGS.md` | role-match |
| `docs_contract_test.exs` (01 to 04), `reconcile_test.exs` (03, 04), `promotion_eligibility_test.exs` (04) pins | 01 to 04 | test | file-I/O | themselves | self |
| `ARCHITECTURE.md`, `docs/releasing.md`, `.planning/PROJECT.md` (04), `.planning/reference/CI-EFFICIENCY.md` (keyed mirror, research "Keyed local mirror"; 01, 05) | 01, 04, 05 | docs | file-I/O | themselves | self |

## Pattern Assignments: 199-01 documented path

### `test/support/guides.ex` (new: `fence!/2`, `compile!/2`)

**Analog:** `test/support/release/snippet_parity.ex` (fence reader), `install_line.ex` (load order header).

Load-order header (`install_line.ex:1-5`); the equivalent here is `Code.require_file("release/snippet_parity.ex", __DIR__)`:

```elixir
# test_helper.exs requires test/support files in path order, and this one sorts before
# package_contract.ex and shipped_docs.ex; requiring them here (a no-op once loaded) keeps the
# compile warning-free under --warnings-as-errors.
Code.require_file("package_contract.ex", __DIR__)
Code.require_file("shipped_docs.ex", __DIR__)
```

Reuse, do not re-parse (`snippet_parity.ex:115-117`; each fence is `%{lang, body, start, stop}`):

```elixir
def elixir_fences(text), do: Enum.filter(fences(text), &(String.downcase(&1.lang) == "elixir"))
```

`schema_fence/1` and `config_fence/1` (`:128-134`) return the **first** match. `fence!/2` must require
exactly one, so filter `elixir_fences/1` and match `[fence]`, raising with the path and count otherwise.
Keep the module style: `@moduledoc false`, a header comment stating what is covered and not covered, pure
functions (text in, terms out).

Config fence evaluation: nearest existing code is `test/scrypath/readme_contract_test.exs:542-552`
(`Config.Reader.read!/1` on a temp file). Research chose `Config.Reader.eval!/2`, which needs no file.

### `test/release/guide_path_contract_test.exs` (new)

**Analog:** `test/release/snippet_parity_contract_test.exs`.

Copy the shape: untagged header comment saying why (`:1-8`), `use ExUnit.Case, async: true`, planted
cases on in-memory strings, then a real-file block with a non-vacuity assertion (`:183-196`):

```elixir
describe "the real files" do
  test "the real README and golden path each resolve a schema and a config snippet" do
    for path <- ["README.md", "guides/golden-path.md"] do
      text = File.read!(path)
      schema = SnippetParity.schema_fence(text)
      assert schema, "#{path} has no elixir fence containing `use Scrypath,`"
```

D-45 planted runs must assert the planted text differs from the source before using it.

### `test/scrypath/guide_path_live_test.exs` (new; add to the smoke list)

**Analog:** `test/scrypath/live_meilisearch_verification_test.exs:1-41`.

```elixir
use ExUnit.Case, async: false
@moduletag :integration

setup_all do
  database = MeilisearchIntegration.setup_repo!()
  on_exit(fn -> MeilisearchIntegration.cleanup_repo!(database) end)
  :ok
end

setup do
  MeilisearchIntegration.reset_repo!()
  prefix = MeilisearchIntegration.index_prefix()
  # ...register on_exit(delete_indexes([...])) for every index the test can create
```

- `setup_repo!` already creates a `posts` table with `status` and `inserted_at`
  (`meilisearch_integration.ex:167-181`). The guide harness defines the repo and table under the renamed
  namespace (D-45).
- App env: save and restore `:scrypath, :defaults` as `operator_tasks_test.exs` `setup` does
  (`original_defaults = Application.get_env(...)`, restore or delete in `on_exit`).
- `index_prefix/1` (`:68-70`) is unique per VM only; add OS time (research pitfall 2).

### `test/support/meilisearch_integration.ex` (keyed-server helper)

Existing auth pattern to extend (`:208-225`):

```elixir
authorization =
  case meilisearch_api_key() do
    nil -> []
    key -> [{"authorization", "Bearer " <> key}]
  end
```

`request/2` sends no body. Scoped-key creation (`POST /keys`, D-09 and D-30) has no analog: add a
body-taking clause and a helper that raises with the keyed `docker run` instruction when
`meilisearch_api_key/0` is nil. Never skip.

### `Scrypath.apply_settings/2` and its ensure-index step

**Analog 1, the create-wait-apply-wait chain:** `lib/scrypath/reindex.ex:40-45`, with the waiter at
`:178-196` (`maybe_wait_for_result_task/2`).

**Analog 2, apply then wait then public task map:** `meilisearch/settings.ex` `hot_apply/3`:

```elixir
with {:ok, response} <- client(config).update_settings(index_name, wire, config),
     {:ok, task_map} <- TaskPayload.normalize(response),
     {:ok, waited} <- Tasks.wait_for_task(task_map, config) do
```

D-07's `task: %{uid: id, status: :succeeded}` is exactly `Scrypath.Operations.Task.to_public_sync/1`
(`lib/scrypath/operations/task.ex:27-29`). Do not copy `hot_apply`'s `{:hot_apply_failed, _}` wrapper:
D-07 passes errors through.

**Config precedence** (`lib/scrypath/config.ex:13-19`); inspect these three sources for `inline_timeout`
before calling `resolve!`:

```elixir
Application.get_env(:scrypath, :defaults, [])
|> Keyword.merge(per_repo_config(opts))
|> Keyword.merge(opts)
|> Options.validate_runtime_options!()
```

**Create on the live name:** `index_management.ex:20-24` writes to `target_index_name/2`, so pass
`target_index: live_name`. **Public entry:** delegator shape of `Scrypath.reindex/2`
(`lib/scrypath.ex:472-475`) plus `@doc` and `@spec`. **Unsupported backend:** reuse the tuple at
`operator/status.ex:79-80` (`{:unsupported_operator_backend, backend}`).

### `meilisearch/client.ex` new calls

`get_settings/2` (`:31-40`) is the template; research "Code Examples" 1 has the final form. All calls go
through `run_request/5` (`:150-163`), which owns telemetry and auth. A 202 task map and a 404 tuple come
out of `normalize_response/1` (`:188-199`) unchanged.

### `test/scrypath/apply_settings_test.exs` (new)

- Wire-level fake: `Req.Test.stub/2` with `req_options: [plug: {Req.Test, stub}]`, matching on
  `{conn.method, conn.request_path}` (`meilisearch_test.exs`, test "client shapes document writes, deletes,
  and task lookups for sync flows"). This also proves "no create when present".
- Module-level fake: `meilisearch_client: RecordingClient` plus `assert_received`.
- `--no-start` run (D-08): copy the subprocess pattern in `operator_tasks_test.exs:406-416` with the script
  style of `test/support/contract_drift_cli_drift.exs`, adding `--no-start`:

```elixir
{out, code} =
  System.cmd("mix", ["run", "test/support/contract_drift_cli_drift.exs"],
    cd: root,
    env: [{"MIX_ENV", "test"}]
  )
```

### `meilisearch/settings.ex` sortable merge (D-15)

**Analog:** same file `:37-54`. Same shape: read the schema declaration, return unchanged when empty,
append only uncovered names, call it from the pipeline at the end of `resolve/2`.

```elixir
declared = schema_module.__scrypath__(:filterable) |> List.wrap()

if declared == [] do
  settings
else
  existing = filterable_attributes_list(Map.get(settings, :filterable_attributes))
  covered = filterable_covered_names(existing)
  appended = declared |> Enum.reject(&(filterable_name(&1) in covered)) |> ...
  Map.put(settings, :filterable_attributes, existing ++ appended)
end
```

Differences from the analog (D-15): explicit entries stay unchanged, `[]` or `nil` still receive the
declared names, and `["*"]` is kept. Union after normalisation: note B (B-02) reports that all four
`sortable_attributes` spellings already canonicalize to one atom. `compute_drift/2` is at `:425`.
Drift test blocks to extend: `settings_test.exs:408` (`verify_applied/3`) and `:590` (`compute_drift/2`).
Do not take the applied side from an echoing stub: `RecordingTaskClient.get_settings/2`
(`reindex_test.exs:274-292`) answers with the schema's own resolved wire, so it passes on broken code.
Write the applied map by hand, as the server would return it.

### `operator/index_contract_drift.ex` (D-17)

`compare_filterable/2` (`:85-101`) and `compare_sortable/2` (`:103-119`) both read the schema
declaration. `compare_fields/3` in the same file is the analog for reading `declared_wire` instead;
`filterable_declared_names/1` and `filterable_applied_names/1` already handle granular entries.

### Contract tests for L4 and D-44 (new)

`mix_task_reference_contract_test.exs`: use `Scrypath.Release.ShippedDocs.shipped_tasks/0`
(`shipped_docs.ex:131-132`, names derived from `lib/**/*.ex`) rather than a hand list. Header, floors and
planted-string cases as in `shipped_docs_contract_test.exs`. A plain grep also yields `mix scrypath.`
(glob spellings) and trailing periods; normalise both. Today the only dead name is `mix scrypath.reindex`,
and `scrypath_settings_diff_test.exs` asserts it.

`integration_list_contract_test.exs`: read the curated lists through the existing helper
(`test/support/repo_tooling.ex:14`, module `Scrypath.RepoTooling`):

```elixir
def task_source!(relative), do: File.read!(task_path(relative))
```

Reasoned allowlist: copy the `@placeholders` map with `reason` and `revisit` (`install_line.ex:50-59`) and
its "each entry has both and still occurs" test (`install_line_contract_test.exs:50`). Keep the checker
pure so the planted gap is an in-memory string.

## Pattern Assignments: 199-02 Oban queue reading and 199-03 long task history

### `lib/scrypath/oban/inspect.ex` (default reader)

**Optional-dependency guard** (`oban/enqueue.ex:3`): `@compile {:no_warn_undefined, [Oban, Oban.Job, Oban.Repo]}`.

**Instance lookup** (`oban/enqueue.ex:173-178`; D-19 adds `ArgumentError`):

```elixir
defp oban_conf(oban) do
  {:ok, Oban.config(oban)}
rescue
  # "No Oban instance named ... is running": a bare fake module.
  RuntimeError -> :none
end
```

`Oban.Repo` calls already take that `conf` first (`enqueue.ex:153,165,168`).

**Returned map shape** (`examples/scrypath_ecommerce/lib/scrypath_ecommerce_web/controllers/e2e_controller.ex`,
`E2EObanInspector`, lines 1-36). These atom keys are what `State.from_queue_job/1` and
`FailedWork.Translation.queue_attrs/3` read, and what `ScrypathFixtures.ObanJob` imitates:

```elixir
%{id: job.id, state: job.state, worker: job.worker, queue: job.queue,
  args: job.args, errors: job.errors, attempt: job.attempt, max_attempts: job.max_attempts,
  completed_at: job.completed_at, scheduled_at: job.scheduled_at, attempted_at: job.attempted_at}
```

Do not copy from it: the `queue` filter, `fragment("?->>'schema' = ?", ...)`, direct `Repo.all`, limit 100.
Use the portable JSON path and per-state queries in note C (C-05 to C-07) as amended by D-20 to D-22
(note C still lists Dolphin and 5 s per query; both are overruled). `states` stay strings.

**Consumers of safe args (D-24):** `failed_work/translation.ex` (`replay_payload_available?`,
`maybe_queue_recovery`) and `recovery_action.ex` (`put_payload_repo` near `:149`).

### `test/scrypath/oban/inspect_test.exs` (new, real Lite)

**Analog:** `enqueue_unique_test.exs:1-5` (facade) and `:62-105` (setup).

```elixir
start_supervised!(repo)
:ok = Ecto.Migrator.up(repo, 1, ObanSQLiteMigration, log: false)
:ok = Ecto.Adapters.SQL.Sandbox.mode(repo, :manual)
# on_exit removes the db, -wal and -shm files
start_supervised!(
  {@oban, repo: repo, engine: Oban.Engines.Lite, testing: :manual,
   notifier: Oban.Notifiers.PG, queues: false, plugins: false}
)
```

Run `ensure_all_started(:ecto_sql)`, `(:ecto_sqlite3)`, `storage_down` and `storage_up` first (`:62-75`);
per test, `Sandbox.checkout` plus shared mode (`:101-105`). Pass `oban: @oban` and **no**
`oban_inspector` (D-26).

### `test/scrypath/oban/inspect_postgres_test.exs` (new; add to `@postgres_tests`)

Tag shape: `loader_backfill_postgres_test.exs:1-8` (`async: false`, `@moduletag :postgres`). Repo:
`Scrypath.TestSupport.PostgresRepo`, started like `loader_backfill_cases.ex:574-591` (`storage_down`,
`storage_up`, `start_supervised!`, migrator, sandbox `:manual`; it drops only `scrypath_test<partition>`).
`ObanSQLiteMigration` calls `Oban.Migrations.up()`, which dispatches by adapter, so it should serve
Postgres despite its name (not run). A prefixed schema needs its own migration.

### `meilisearch/tasks.ex` windowed read (199-03)

**Analog:** `:39-48`; reuse `normalize_task_page/1` (`:50-67`) as is.

```elixir
filters = [index_uids: [index_uid], types: types, limit: remaining] |> maybe_put_from(from)

with {:ok, response} <- client(config).tasks(filters, config),
     {:ok, page} <- normalize_task_page(response) do
```

No client change is needed for `statuses:`: `encode_task_filters/1` (`client.ex:217-228`) comma-joins list
values. The server spells it `canceled`. Test analog: the `Agent`-backed page list in
`tasks_test.exs:141-178`. Four reads per call means fakes that pop one page per call need four.

### Status, failed-work and inspection results (199-02 queue fields; 199-03 backend fields)

- Defaults live in the `defstruct` maps (`status.ex:14-21`); add the new keys there, in
  `summarize_backend/1` (`:100-106`) and in **both** `summarize_queue/2` clauses (`:108-122`).
- Inspection struct today: `@enforce_keys [:entries, :counts]`. Add `backend:` and `queue:` with defaults,
  not enforced, so hand-built structs keep working.
- D-02 branch goes in `operator.ex:45-58`, where `rollup?` is already split off:

```elixir
case FailedWork.list(schema_module, config, operator_opts) do
  {:ok, rows} when rollup? == true ->
    {:ok, %FailedSyncWorkInspection{entries: rows, counts: FailedWork.reason_class_counts(rows)}}
  {:ok, rows} -> {:ok, rows}
```

- Document each new field in the module docs in the style of `failed_work.ex:11-20`.

### CLI output and Mix tasks (199-02; history lines 199-03)

- Line list renderers: `operator_task.ex:132-147` with `yes_no/1` (`:352-353`).
- Additive JSON: put `"queue"` / `"backend"` beside `"counts"` in `failed_work_public_map/2` (`:179-191`).
- Readable errors: add `format_reason/1` clauses (`:343-347`).
- D-37 replaces `find_failed_work!/2` (`:107-112`); keep `Mix.raise` for the two-retryable case.
- Detailed call with shape match, already used by `mix/tasks/scrypath.failed.ex` `--json` path; the plain
  path there and in `scrypath.retry.ex:29-31` move to it.
- Test fakes: `operator_tasks_test.exs:8-60` (client filtering by `index_uids` and `types`, inspector,
  defaults in `setup`). It ignores `statuses` and returns no `total`.

### Fixtures: fake client, stress scenario, unreadable backend (199-03)

**Fake honoring `statuses`:** `fake_meilisearch_client.ex:29-45`. Add the filter in this pipeline so it
applies before `"total"` (research pitfall 9):

```elixir
matching =
  tasks
  |> Enum.filter(&(is_nil(uids) or &1["indexUid"] in uids))
  |> Enum.filter(&(is_nil(types) or &1["type"] in types))
  |> Enum.sort_by(& &1["uid"], :desc)
```

**Unreadable backend:** the same fake already passes `{:error, reason}` given as `:meilisearch_tasks`
straight through (`:20-21`). Build the scenario with `Logistify.build/2` (`logistify.ex:79-96, 119-130`)
using an error tuple as `tasks`, for example `{:transport_error, :fixture}`; `check.ex:629-634` treats a
non-list as no tasks and `:961-964` matches `expect` by the tuple's first element. Register it in
`scenarios.ex` `builders/0` (ordinary states before stress ones) and update `states/0`.

**Dependents of `:logistify_history_over_limit_f1` and the old error:**
`storybook/areas/{health_schema_row,health_verdict,failed_summary}.story.exs`,
`test/support/copy_surfaces.ex:138-143` (`failed_sync.scoped_load_error`, which two rules in
`test/support/copy_rules.json` also name, near `:115` and `:262`),
`fixtures_round_trip_test.exs:266-328` (stress list at `:281`), `fixtures_check_test.exs:206`,
`live/fixtures_tracer_test.exs:157`, `live/failed_sync_live_test.exs:1124`,
`live/posture_live_test.exs:978`, `fixtures/scrypath_fixtures/README.md:64`, and the module docs in
`logistify.ex:15-18` (all `test/` and `storybook/` paths are under `scrypath_ops/`).

### Stories (199-03)

**Analog:** `scrypath_ops/storybook/areas/health_schema_row.story.exs`. Add a tuple to the list; the loop
builds the `Variation` with the adopter, persona, job and proof note:

```elixir
for {id, scenario_id, adopter, description} <- [
      {:logistify_history_over_limit_f1_not_checked, :logistify_history_over_limit_f1,
       "Logistify", "Logistify, task history over the limit: the row says Not checked ..."}
    ] do
  scenario = ScrypathFixtures.Scenarios.get!(scenario_id, now)
```

`variations/0` runs with no application started: call only `Scrypath.sync_status/2` /
`failed_sync_work/2` and `Posture.build/3`.

### ScrypathOps screens (199-02; hidden-history copy 199-03)

**Unused versus unread queue** is already correct at `search_health.ex:149-153`; apply the same split at
`:451`, and to retained evidence:

```elixir
<%= if Posture.queue_unused?(@status) do %>
  <.ops_condition word="Queue not used" />
<% else %>
  Queue <.ops_condition word="Not observed" />
<% end %>
```

The source of the false retained value is `posture.ex:357-364`
(`%{state: nil, checked_at: snapshot_at, unused?: true}` for any unobserved queue); the predicate is
`posture.ex:272-273`.

**New error copy:** one clause per reason beside `search_health.ex:498-514`; replace the truncation clause
at `:507`:

```elixir
defp fetch_error_copy({:transport_error, _exception}),
  do: "Could not connect to the search backend."
```

**Control room (D-33):** `control_room_live.ex:159-162` and headline `:214`; matching evidence string in
`posture.ex` `classify/1` `:ok` clause (`:410-416`).

**Detailed call for `sync_drift_live.ex:991-996`** (today the plain list): copy
`failed_sync_live.ex:260-265`:

```elixir
case Scrypath.failed_sync_work(mod, opts) do
  {:ok, %FailedSyncWorkInspection{entries: entries}} -> {:ok, entries}
  {:ok, rows} when is_list(rows) -> {:ok, rows}
  {:error, reason} -> {:error, reason}
end
```

with `opts = Keyword.put(opts, :reason_class_counts, true)` as `reload_schema/2` does.

**Copy and tests:** wording rules are data in `scrypath_ops/test/support/copy_rules.json`, terms in
`GLOSSARY.md` (Pending is a count; Queued is one update's step). A new named screen state gets a render
clause and state anchor in `copy_surfaces.ex` and must be listed in the `surfaces` of a `copy_rules.json` row (the
contract fails on a registered surface no row uses). Unread-queue assertion pattern: `posture_live_test.exs`, from the test at `:389`
(`condition_words(html)`, `refute has_element?(... [data-sync-status])`).

## Pattern Assignments: 199-04 reindex, promotion and ids (the close is 199-05)

### `lib/scrypath/reindex.ex` (D-39, D-41)

Insert before the create inside the existing `with` (`:40-42`); keep the injectable `meilisearch` module
(`:20`) so every new call goes through it, and keep opts splitting (`:23-25`) unchanged. Wait on every task
with `maybe_wait_for_result_task/2`. Warning log plus ignore (claim release failure): `Logger.warning`
style at `:133-135`. Design and rules: research, "D-39".

### Stateful fake index client (new)

No stateful server fake exists. Research puts the fake at the `meilisearch_client:` level, under the real
`Scrypath.Meilisearch` module. Compose from:

- `meilisearch/tasks_test.exs:7-31`: fake client reading state from an `Agent` passed through config.
- `meilisearch/tasks_test.exs:369-381` (`RecordingClient`): the raw accepted-task map a client returns
  (`"taskUid"`, `"indexUid"`, `"status"`, `"type"`).
- `reindex_test.exs:262-272` (`RecordingTaskClient.task/2`): answering the task poll.
- Per-test hooks through the process dictionary, as `ChunkedBackfill` (`reindex_test.exs:386-389`) and
  `reconcile_test.exs:8-14` do, because reindex rejects unknown options.
- `backfill:` fake: `RecordingBackfill` (`reindex_test.exs:295-350`).

Research has the test sketch.

### Fake `get_index` / `delete_index` additions

Smallest template (`test/support/loader_backfill_fixtures.ex:186-199`):

```elixir
def create_index(schema_module, primary_key, config) do
  send(self(), {:create_index, schema_module, primary_key, config})
  {:ok, %{target_index: Keyword.fetch!(config, :target_index)}}
end
```

Return live present and target `{:error, {:http_error, 404, %{}}}` so existing order assertions hold.

### `operator/reconcile.ex` (D-34 to D-36)

Fail-closed shape to reuse for an unreadable or missing index: the non-Meilisearch branch `:142-151`
(`observed?: false`, but keep `:pending` when a pending task exists). Repair action `cond`: `:217-241`.
Report test style: `reconcile_test.exs:42-110` (it pins the old `:reindex` action at `:104`).

### Promotion block and copy

`promotion_eligibility.ex:52-59`: add the clause above `failed_work?`.

```elixir
cutover_pending?(context) ->
  {:blocked, :cutover_pending}

failed_work?(context) ->
  {:blocked, :failed_work}
```

Reason text is one clause per atom, lower case, imperative, no period (`sync_drift_live.ex:1460-1476`):

```elixir
defp promotion_reason(:target_unobserved), do: "observe the prepared target index first"
```

Progress copy clauses at `:1824-1833`; help paragraph at `help_live.ex:164`. Test pattern:
`promotion_eligibility_test.exs` `ready_context/0` plus `put_in/2` per case.

### Demo swap fixture

`e2e_recovery.ex` `ensure_index_settings!/4` (`:335`) shows the raise-on-failure, wait-for-task style
for demo preparation. `read_document/3` (`:407`) shows keyed raw reads with a 404 match; prefer the
new `Client.get_index/2` and `delete_index/2`.

## Shared Patterns

### Errors
Library calls return tagged tuples and chain with `with`; unknown reasons pass through
(`meilisearch/client.ex:188-199`, `reindex.ex:40-69`). The only new reasons are the three tagged tuples
in D-01; D-24 forbids exception messages inside them.

### Test seams
`meilisearch_client:` (`client(config)` helper in `tasks.ex:208-210`, `index_management.ex:51-53`),
`meilisearch:` and `backfill:` for reindex, `req_options: [plug: {Req.Test, stub}]` for wire shape. Route
every new HTTP call through `client(config)`.

### Optional Oban
No compile-time Oban reference without the `no_warn_undefined` attribute or an
`if Code.ensure_loaded?(...)` wrapper (`test/support/oban_sqlite_migration.ex:1`). Prove with
`mix verify.no_optional_deps`.

### Contract tests
Untagged under `test/release/`, header comment naming the lane that runs it, pure checker under
`test/support/release/` or inline, planted in-memory failures, non-vacuity floor on the real files,
exceptions carrying `reason` and `revisit`.

### Live tests
Listed in a `dev/mix/tasks/verify.*` list (one `mix test` per file), `async: false`, key from
`MeilisearchIntegration.meilisearch_api_key/0`, indexes deleted in `on_exit`.

### Guide edits
README and golden-path schema and config fences are compared byte for byte (`SnippetParity.check/3`, via
`assert_snippet_parity/1` at `readme_contract_test.exs:503`); change them in one commit. Heading and phrase pins are in
`docs_contract_test.exs` (package lane only).

## No Analog Found

| Need | In file | Use instead |
|---|---|---|
| Creating scoped Meilisearch keys in tests | `meilisearch_integration.ex` | note A (D-09 actions) and note D |
| `Code.with_diagnostics/1` and `Config.Reader.eval!/2` | `test/support/guides.ex` | research "Guide harness facts", pitfall 13 (diagnostics not run under `mix test`) |
| Querying `Oban.Job` through `Oban.Repo.all/3` with prefix and timeout budget | `oban/inspect.ex` | note C (C-03, C-05 to C-07), D-22 |
| Prefixed Oban schema on Postgres with a `prepare_query` repo | `inspect_postgres_test.exs` | note C |
| Claim index around a delete | `reindex.ex` | research "D-39: closing the check-then-delete race" |

## Metadata

**Analog search scope:** `lib/`, `dev/mix/tasks/`, `test/`, `fixtures/`, `scrypath_ops/{lib,test,storybook}`,
`examples/scrypath_ecommerce/`, `guides/`, `README.md`
**Method:** read-only source reads and searches; no test, build or live run. Some excerpts are condensed
(lines joined or elided), so open the cited range before copying
**Pattern extraction date:** 2026-11-30
**Line numbers:** read at branch `gsd/phase-199-documented-path-works`; those marked "near" were located by
search, and all can move after the first plan edits a file
