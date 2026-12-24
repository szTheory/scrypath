# Phase 199 reproduction record (PATH-01, D-43)

Each plan's first commit holds tests and test support only and fails on the code as it was. This file
records what failed, on which commit, with which command, and which commit turned it green. A commit never
records its own SHA: a row's SHA is written after the commit exists and lands with the next commit. No
recorded SHA is rebased, amended or force-pushed afterwards.

## Where these commits live

The commits named below reached `main` as one squash commit, pull request
[#200](https://github.com/szTheory/scrypath/pull/200), so they are not ancestors of `main`. GitHub keeps
the pull request head. To get them in any clone:

```bash
git fetch origin refs/pull/200/head
```

On 2026-12-01 that ref resolved to `ac21717a6b3c2f60f37692c086a20e67cd81e219`, and every commit SHA written in
this file was an ancestor of it.

## How to read a row

| Kind | Meaning | Counted as a reproduced defect |
|---|---|---|
| behavioral | The shipped code or guide runs and gives the wrong adopter-visible result | yes |
| offline contract | A contract test reads the shipped files and finds the defect without running it | yes |
| absent feature | The call, command or text a test needs does not exist yet, so it can only fail that way | no |

Tests that pass on the unfixed code are listed under "Guards and negative controls" and are never counted
as reproductions.

## 199-01

- Base SHA (branch head before the plan): `d419989d16b38cc8b9cd321b305fe7a482ac388d`
- Red SHA (`test(199-01): documented path defects fail on current code`): `e1d824696f07850f218ccb129be85940e1020c1e`
- Fix SHAs: `13a17e82f4` (`apply_settings/2`), `fc7c3790f7` (sortable and set comparison), `ba57746d21`
  (guides and message). `git merge-base --is-ancestor e1d824696f <fix>` exits 0 for each.

### Red check R1

Run from the repository root with `lib/` committed and a keyed Meilisearch 1.15 on `127.0.0.1:7700`. It
swaps only `lib/` back to the red commit, runs the ten files and restores `lib/` from `HEAD`. It counts as
red only when the run exits non-zero with assertion failures and no compile error. The plan's version also
refuses a dirty `lib/` and any tracked change outside `lib/`, `.planning/` and `.impeccable/` since the red
commit.

```bash
export ASDF_ELIXIR_VERSION=1.19.0-otp-28 ASDF_ERLANG_VERSION=28.5
red="$(git log -1 --format=%H -F --grep='test(199-01): documented path defects fail on current code')"
git restore --source="$red" --staged --worktree -- lib
SCRYPATH_INTEGRATION=1 SCRYPATH_MEILISEARCH_URL=http://127.0.0.1:7700 \
  SCRYPATH_MEILISEARCH_API_KEY=ci-only-throwaway-master-key mix test \
  test/scrypath/apply_settings_test.exs test/scrypath/guide_path_live_test.exs \
  test/release/guide_path_contract_test.exs test/release/mix_task_reference_contract_test.exs \
  test/release/integration_list_contract_test.exs test/scrypath/meilisearch/settings_test.exs \
  test/scrypath/operator/index_contract_drift_test.exs test/scrypath/reindex_test.exs \
  test/scrypath/live_meilisearch_verification_test.exs test/scrypath/docs_contract_test.exs
git restore --source=HEAD --staged --worktree -- lib
```

Result on the committed head `13a17e82f4`: exit 0 from the check; the run on the red tree exited 2 with
239 tests, 56 assertion failures and no compile error, and `lib/` was restored. Every red row below names
one of those numbered failures.

### Green commands

`KEYED` is `SCRYPATH_INTEGRATION=1 SCRYPATH_MEILISEARCH_URL=http://127.0.0.1:7700
SCRYPATH_MEILISEARCH_API_KEY=ci-only-throwaway-master-key`, with the toolchain export above.

| ID | Command | Result |
|---|---|---|
| G1 | `mix test test/scrypath/apply_settings_test.exs` and `KEYED mix test test/scrypath/guide_path_live_test.exs --only describe:"apply_settings/2 against a keyed server"` | green on `13a17e82f4`: 10 and 2 tests, 0 failures |
| G2 | `mix test test/scrypath/meilisearch/settings_test.exs test/scrypath/operator/index_contract_drift_test.exs test/scrypath/reindex_test.exs test/scrypath/apply_settings_test.exs` and `KEYED mix test --include integration test/scrypath/live_meilisearch_verification_test.exs` | green on `fc7c3790f7`: 109 and 6 tests, 0 failures |
| G3 | `mix test test/release test/scrypath/docs_contract_test.exs test/scrypath/readme_contract_test.exs test/mix/tasks/scrypath_settings_diff_test.exs` and `KEYED mix test --include integration test/scrypath/guide_path_live_test.exs` | green on `ba57746d21`: 298 tests (3 excluded) and 10 tests, 0 failures; the live verification file also passed (6 tests) |

G1 leaves out `--include integration` on purpose. `SCRYPATH_INTEGRATION=1` already lets the tag run, and
the extra flag re-includes every integration test, which defeats the `--only describe:` filter (seen on
`13a17e82f4`: 10 tests ran, 8 of them not yet fixed).

### Red rows

| ID | Requirement | Test file | Test | Kind | Base SHA | Red SHA | Command | Exit | Trimmed failing assertion | Verdict | Fix SHA | Green command |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 01-01 | PATH-02 | `test/scrypath/guide_path_live_test.exs` | the guide's own steps return the published posts newest first | behavioral | `d419989d16` | `e1d824696f` | R1 | 2 | `{:error, :publish, "function GuidePath….Blog.Post.changeset/2 is undefined or private"}`, expected `{:ok, [4, 1, 2]}` | reproduced | `ba57746d21` | G3 |
| 01-02 | PATH-02 | `test/scrypath/guide_path_live_test.exs` | the guide's config authenticates against a keyed server | behavioral | `d419989d16` | `e1d824696f` | R1 | 2 | `{:error, {:http_error, 401, %{"code" => "missing_authorization_header"}}}` from `Scrypath.sync_record/3` | reproduced | `ba57746d21` | G3 |
| 01-03 | PATH-02 | `test/scrypath/guide_path_live_test.exs` | the documented actions are enough for the whole golden path | behavioral | `d419989d16` | `e1d824696f` | R1 | 2 | under a scoped key with the D-09 actions: `{:error, :publish, "…Blog.Post.changeset/2 is undefined or private"}` | reproduced | `ba57746d21` | G3 |
| 01-04 | PATH-02 | `test/scrypath/docs_contract_test.exs` | golden path owns the settings step | offline contract | `d419989d16` | `e1d824696f` | R1 | 2 | `expected docs to include "## Apply index settings"` | reproduced | `ba57746d21` | G3 |
| 01-05 | PATH-02 | `test/release/guide_path_contract_test.exs` | there is one search block and it asks for the first page | offline contract | `d419989d16` | `e1d824696f` | R1 | 2 | `assert [search] = search_fences(…)` matched two blocks, one asking for page 2 | reproduced | `ba57746d21` | G3 |
| 01-06 | PATH-02 | `test/release/guide_path_contract_test.exs` | every filterable and sortable attribute is in fields: | offline contract | `d419989d16` | `e1d824696f` | R1 | 2 | golden path: `{:not_projected, …, :filterable, [:status]}`, `{:not_projected, …, :sortable, [:inserted_at]}` | reproduced | `ba57746d21` | G3 |
| 01-07 | PATH-02 | `test/release/guide_path_contract_test.exs` | the schema and context fences compile with no diagnostics | offline contract | `d419989d16` | `e1d824696f` | R1 | 2 | golden path: `….Blog.Post.changeset/2 is undefined or private` | reproduced | `ba57746d21` | G3 |
| 01-08 | PATH-02 | `test/release/guide_path_contract_test.exs` | the config fence reads the API key from the environment | offline contract | `d419989d16` | `e1d824696f` | R1 | 2 | no `meilisearch_api_key:` line in the config fence | reproduced | `ba57746d21` | G3 |
| 01-09 | PATH-02 | `test/release/guide_path_contract_test.exs` | guides/getting-started.md schema and context fences compile with no diagnostics | offline contract | `d419989d16` | `e1d824696f` | R1 | 2 | `guide code does not compile: undefined function update_post/2` | reproduced | `ba57746d21` | G3 |
| 01-10 | PATH-02 | `test/release/guide_path_contract_test.exs` | guides/phoenix-walkthrough.md schema and context fences compile with no diagnostics | offline contract | `d419989d16` | `e1d824696f` | R1 | 2 | `guide code does not compile: undefined function update_post/2` | reproduced | `ba57746d21` | G3 |
| 01-11 | PATH-02 | `test/release/guide_path_contract_test.exs` | guides/getting-started.md repeats the golden path's schema and context fences byte for byte | offline contract | `d419989d16` | `e1d824696f` | R1 | 2 | both fences `:differs` (the walkthrough fails the same way) | reproduced | `ba57746d21` | G3 |
| 01-12 | PATH-02 | `test/release/guide_path_contract_test.exs` | guides/phoenix-walkthrough.md projects every filterable and sortable attribute | offline contract | `d419989d16` | `e1d824696f` | R1 | 2 | `:status` and `:inserted_at` not in `fields:` (getting-started the same) | reproduced | `ba57746d21` | G3 |
| 01-13 | PATH-02 | `test/release/guide_path_contract_test.exs` | guides/getting-started.md links to the settings step | offline contract | `d419989d16` | `e1d824696f` | R1 | 2 | `[missing_link: "guides/getting-started.md"]` (walkthrough the same) | reproduced | `ba57746d21` | G3 |
| 01-14 | PATH-02 | `test/release/guide_path_contract_test.exs` | guides/getting-started.md searches published posts, newest first, in every web example | offline contract | `d419989d16` | `e1d824696f` | R1 | 2 | `{:search_without, …, :sort}` and `:filter` (walkthrough the same) | reproduced | `ba57746d21` | G3 |
| 01-15 | PATH-02 | `test/release/guide_path_contract_test.exs` | guides/phoenix-walkthrough.md LiveView handles a missing q | offline contract | `d419989d16` | `e1d824696f` | R1 | 2 | `[handle_params_matches_on_params: …]` (getting-started the same) | reproduced | `ba57746d21` | G3 |
| 01-16 | PATH-02 | `test/release/guide_path_contract_test.exs` | guides/getting-started.md preloads no association the schema lacks | offline contract | `d419989d16` | `e1d824696f` | R1 | 2 | the guide contains `preload: [:author]` (walkthrough the same) | reproduced | `ba57746d21` | G3 |
| 01-17 | PATH-02 | `test/release/guide_path_contract_test.exs` | the phoenix-contexts example is the golden path's context fence | offline contract | `d419989d16` | `e1d824696f` | R1 | 2 | the two context fences differ | reproduced | `ba57746d21` | G3 |
| 01-18 | PATH-02 | `test/release/guide_path_contract_test.exs` | the Phoenix example's Post projects every filterable and sortable attribute | offline contract | `d419989d16` | `e1d824696f` | R1 | 2 | example `Post`: `{:not_projected, …, :sortable, [:inserted_at]}` | reproduced | `ba57746d21` | G3 |
| 01-19 | PATH-02 | `test/scrypath/docs_contract_test.exs` | relevance tuning owns the upgrade note for 0.3.21 and earlier | offline contract | `d419989d16` | `e1d824696f` | R1 | 2 | `expected docs to include "Upgrading from 0.3.21 or earlier"` | reproduced | `ba57746d21` | G3 |
| 01-20 | PATH-02 | `test/scrypath/guide_path_live_test.exs` | the documented release command applies settings with no application started | absent feature | `d419989d16` | `e1d824696f` | R1 | 2 | `expected exactly one bash fence containing "bin/my_app eval" in guides/golden-path.md, found 0` | absent, not counted | `ba57746d21` | G3 |
| 01-21 | PATH-02 | `test/scrypath/apply_settings_test.exs` | creates a missing live index keyed on document_id, applies the settings and waits | absent feature | `d419989d16` | `e1d824696f` | R1 | 2 | `function Scrypath.apply_settings/2 is undefined or private` (all 10 tests of the file) | absent, not counted | `13a17e82f4` | G1 |
| 01-22 | PATH-02 | `test/scrypath/guide_path_live_test.exs` | creates the missing live index keyed on the document id and waits | absent feature | `d419989d16` | `e1d824696f` | R1 | 2 | `function Scrypath.apply_settings/1 is undefined or private` (the rerun test the same) | absent, not counted | `13a17e82f4` | G1 |
| 01-23 | PATH-03 | `test/scrypath/meilisearch/settings_test.exs` | declared sortable fields are sent without a settings: override | behavioral | `d419989d16` | `e1d824696f` | R1 | 2 | payload sortable key `:not_sent`, expected `["title", "rank"]` | reproduced | `fc7c3790f7` | G2 |
| 01-24 | PATH-03 | `test/scrypath/live_meilisearch_verification_test.exs` | declared sortables reach the live index and a sorted search returns their order | behavioral | `d419989d16` | `e1d824696f` | R1 | 2 | HTTP 400 `invalid_search_sort`: attribute `inserted_at` is not sortable | reproduced | `fc7c3790f7` | G2 |
| 01-25 | PATH-03 | `test/scrypath/meilisearch/settings_test.exs` | explicit entries stay in order and declared names are appended, in every spelling | behavioral | `d419989d16` | `e1d824696f` | R1 | 2 | declared names missing beside explicit ones (first: `:sortable_attributes`, `:replace`) | reproduced | `fc7c3790f7` | G2 |
| 01-26 | PATH-03 | `test/scrypath/meilisearch/settings_test.exs` | an explicit empty list or nil still gets the declared names | behavioral | `d419989d16` | `e1d824696f` | R1 | 2 | value `[]` sent without the declared names | reproduced | `fc7c3790f7` | G2 |
| 01-27 | PATH-03 | `test/scrypath/meilisearch/settings_test.exs` | an explicit wildcard is kept with the declared names appended | behavioral | `d419989d16` | `e1d824696f` | R1 | 2 | `["*"]`, expected `["*", "title", "rank"]` | reproduced | `fc7c3790f7` | G2 |
| 01-28 | PATH-03 | `test/scrypath/meilisearch/settings_test.exs` | atom entries count as the declared name and are not appended twice | behavioral | `d419989d16` | `e1d824696f` | R1 | 2 | `[:rank]`, expected `[:rank, "title"]` | reproduced | `fc7c3790f7` | G2 |
| 01-29 | PATH-03 | `test/scrypath/meilisearch/settings_test.exs` | verify_applied accepts the order the server stores sortables and stop words in | behavioral | `d419989d16` | `e1d824696f` | R1 | 2 | `{:error, {:settings_drift, [{"stopWords", ["the", "a"], ["a", "the"]}]}}` | reproduced | `fc7c3790f7` | G2 |
| 01-30 | PATH-03 | `test/scrypath/meilisearch/settings_test.exs` | order and duplicates do not drift for the five set-valued keys | behavioral | `d419989d16` | `e1d824696f` | R1 | 2 | drift on `dictionary`, `nonSeparatorTokens`, `separatorTokens`, `sortableAttributes`, `stopWords` | reproduced | `fc7c3790f7` | G2 |
| 01-31 | PATH-03 | `test/scrypath/live_meilisearch_verification_test.exs` | settings the server stores in its own order are not reported as drift | behavioral | `d419989d16` | `e1d824696f` | R1 | 2 | live server: drift on `stopWords` `["the", "a"]` against `["a", "the"]` | reproduced | `fc7c3790f7` | G2 |
| 01-32 | PATH-03 | `test/scrypath/live_meilisearch_verification_test.exs` | a managed reindex with cutover succeeds on an existing live index | behavioral | `d419989d16` | `e1d824696f` | R1 | 2 | `{:error, {:settings_drift, [{"stopWords", …}]}}` instead of `cutover: true` | reproduced | `fc7c3790f7` | G2 |
| 01-33 | PATH-03 | `test/scrypath/meilisearch/settings_test.exs` | atom names match the strings the server returns, nested included | behavioral | `d419989d16` | `e1d824696f` | R1 | 2 | drift on `distinctAttribute`, `rankingRules`, `typoTolerance` between atoms and strings | reproduced | `fc7c3790f7` | G2 |
| 01-34 | PATH-03 | `test/scrypath/reindex_test.exs` | atom ranking_rules match the rule names the server returns | behavioral | `d419989d16` | `e1d824696f` | R1 | 2 | managed reindex returns `{:error, {:settings_drift, [{"rankingRules", [:words, …], …}]}}` | reproduced | `fc7c3790f7` | G2 |
| 01-35 | PATH-03 | `test/scrypath/operator/index_contract_drift_test.exs` | explicit extra sortable and filterable entries are not reported as only applied | behavioral | `d419989d16` | `e1d824696f` | R1 | 2 | `[only_applied: "extra"]`, expected `[]` | reproduced | `fc7c3790f7` | G2 |
| 01-36 | PATH-06 (lead 4) | `test/release/mix_task_reference_contract_test.exs` | every mix scrypath task named in lib/, guides/ and docs/ ships | offline contract | `d419989d16` | `e1d824696f` | R1 | 2 | `[{"lib/mix/tasks/scrypath.settings.diff.ex", "scrypath.reindex"}]` | reproduced | `ba57746d21` | G3 |

Row 01-02 also covers "the guide's publish example is what its search then returns", which fails on the
red tree with the same HTTP 401.

Rows 01-01 to 01-03 stop at the first broken step of the guide. The defects behind that step (no settings
step, `:status` and `:inserted_at` not projected, page 2) cannot be observed from the guide alone on the
red tree, so rows 01-04 to 01-06 record them offline, and the planted cases below show their live effect once
the guide runs.

One extra observation on the base tree, from a test that was not committed (it needed its own keyed
configuration, which the guide test may not inject, and it could only pass after the whole plan): the guide's
schema fence, synced with `Scrypath.sync_records/3` under a keyed configuration and searched with
`filter: [status: "published"], sort: [desc: :inserted_at]`, answered HTTP 400 `invalid_search_filter`.

### Guards and negative controls (pass on the red tree)

| Test file | Test | Label |
|---|---|---|
| `test/scrypath/meilisearch/settings_test.exs` | a schema that declares no sortable: sends no sortable key | guard |
| `test/scrypath/meilisearch/settings_test.exs` | a schema that declares no sortable: keeps an explicit value as written | guard |
| `test/scrypath/meilisearch/settings_test.exs` | a set-valued key still drifts when the members differ | negative control |
| `test/scrypath/meilisearch/settings_test.exs` | rankingRules order still drifts | negative control |
| `test/scrypath/meilisearch/settings_test.exs` | searchableAttributes order still drifts | negative control |
| `test/release/integration_list_contract_test.exs` | all five tests (D-44), including the planted in-memory gap | guard |
| `test/release/mix_task_reference_contract_test.exs` | the scan reads real files, and the three planted cases | guard |
| `test/release/guide_path_contract_test.exs` | the checks read real fences | guard |
| `test/release/guide_path_contract_test.exs` | the six planted cases | negative control |

### Planted live cases (fail on the red tree, not counted)

The three tests under "planted failures" in `test/scrypath/guide_path_live_test.exs` first assert that
their edit changed the guide. On the red tree the guide has no settings step and no `:status` or
`:inserted_at` in `fields:`, so they fail on that assertion and reproduce nothing. After the fix they prove
the live effect of each plant: HTTP 400 `invalid_search_filter`, zero hits with no error, and a wrong order
with no error.

## 199-02

- Base SHA (branch head before the plan): `f50cf9b59dab3219469ab970e4fff43f88c69c75`
- Red SHA (`test(199-02): unread Oban queue and retry lookup fail on current code`): `9fcb5b0354bf815d3877a58b5b24d8cff3007f38`
- Fix SHAs: `01268160a4` (the reader, wired through status and failed work), `4e86f1ab5a` (bounds, errors,
  safe fields, the plain-list rule and retry by id), `65ea637b76` (Mix output, Mix task callers and guides).
  `git merge-base --is-ancestor 9fcb5b0354 <fix>` exits 0 for each. The screen fix is `9544c48250`; its rows
  are under "Screen rows".
- One mistake in the red commit: it also reworded two `mix verify.postgres` messages that an existing test
  (`test/mix/tasks/verify_postgres_test.exs`) pins. R2 does not run that file. The full core lane on
  `9544c48250` failed on it (1448 tests, 1 failure), and `b8b7f47a33` restored the messages.

Last code head of the plan: `b8b7f47a33`. On it, `mix verify.core --exclude integration --exclude
docs_contract` (1448 tests, 0 failures), the keyed `mix verify.backend` with Postgres (the Oban file: 5
tests) and `PGPORT=5434 mix verify.ops_ui` (2 doctests and 831 tests) passed.

### Red check R2

The plan's check, run from the repository root on a committed tree with the task-scoped Postgres up. It
refuses a dirty `lib/` and any tracked change outside `lib/`, `.planning/` and `.impeccable/` since the red
commit, swaps only `lib/` back to the red commit with `git restore --source=<red> --staged --worktree --
lib`, runs the five files below with `SCRYPATH_POSTGRES_URL`, and restores `lib/` from `HEAD`.

Result on `01268160a4`: the check exited 0; the run on the red tree exited 2 with 87 tests, 47 assertion
failures and no compile error, and `lib/` was restored. Every red row below names one of those numbered
failures, located in the row's file.

### Runs on the unfixed code

U2 is the five test files run from the repository root on the base head plus these test changes, before the
red commit, with the task-scoped Postgres on `127.0.0.1:5434`: exit 2, 87 tests, 47 failures, no compile
error and no warning.

```bash
export ASDF_ELIXIR_VERSION=1.19.0-otp-28 ASDF_ERLANG_VERSION=28.5
SCRYPATH_POSTGRES_URL=postgres://postgres:postgres@127.0.0.1:5434 mix test \
  test/scrypath/oban/inspect_test.exs test/scrypath/oban/inspect_postgres_test.exs \
  test/scrypath/operator/failed_work_test.exs test/scrypath/operator/status_test.exs \
  test/scrypath/mix_tasks/operator_tasks_test.exs
```

Two test mistakes were found and corrected before the red commit, while the tests were checked against a
working-tree prototype: a result matched on `job:` where the retry returns `task:`, and a telemetry event
name that never fired. U2 is the run of the corrected files on unfixed `lib/`.

### Green commands

| ID | Command | Result |
|---|---|---|
| G4 | `mix test test/scrypath/oban/inspect_test.exs --only describe:"default reader"` | green on `01268160a4`: 9 tests, 0 failures (18 excluded) |
| G5 | `mix test test/scrypath/oban test/scrypath/operator test/scrypath/mix_tasks/operator_tasks_test.exs` | on `4e86f1ab5a`: as written exit 2, 255 tests, the only 10 failures being rows 02-38 to 02-47 (Mix output, fixed in the next commit); with `--exclude "describe:queue observation in Mix output"` 244 tests, 0 failures (16 excluded) |
| G6 | `mix test test/scrypath/mix_tasks/operator_tasks_test.exs test/scrypath/docs_contract_test.exs test/release` | green on `65ea637b76`: 289 tests, 0 failures (3 excluded) |
| G7 | `SCRYPATH_POSTGRES_URL=postgres://postgres:postgres@127.0.0.1:5434 mix test --include postgres test/scrypath/oban/inspect_postgres_test.exs` | green on `4e86f1ab5a`: 5 tests, 0 failures |

### Red rows

| ID | Requirement | Test file | Test | Kind | Base SHA | Red SHA | Command | Exit | Trimmed failing assertion | Verdict | Fix SHA | Green command |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 02-01 | PATH-04 | `test/scrypath/oban/inspect_test.exs` | a discarded upsert job is returned by failed_sync_work/2 and counted by sync_status/2 | behavioral | `f50cf9b59d` | `9fcb5b0354` | R2 | 2 | `failed_sync_work/2` returned `{:ok, []}` for a discarded job enqueued by Scrypath | reproduced | `01268160a4` | G4 |
| 02-02 | PATH-04 | `test/scrypath/oban/inspect_test.exs` | with no running instance the status says the queue was not observed | behavioral | `f50cf9b59d` | `9fcb5b0354` | R2 | 2 | `queue.observed?` true with empty lists and no running instance | reproduced | `01268160a4` | G4 |
| 02-03 | PATH-04 | `test/scrypath/oban/inspect_test.exs` | reconcile_sync/2 stays ok and carries the not-observed queue | behavioral | `f50cf9b59d` | `9fcb5b0354` | R2 | 2 | reconcile reported an observed queue with no running instance | reproduced | `01268160a4` | G4 |
| 02-04 | PATH-04 | `test/scrypath/oban/inspect_test.exs` | returns this schema's upsert and delete jobs for the current index only | behavioral | `f50cf9b59d` | `9fcb5b0354` | R2 | 2 | ids `[]`, expected the matching upsert and delete jobs `[1, 2]` | reproduced | `01268160a4` | G4 |
| 02-05 | PATH-04 | `test/scrypath/oban/inspect_test.exs` | returns related-worker jobs by owner schema, whatever index they carry | behavioral | `f50cf9b59d` | `9fcb5b0354` | R2 | 2 | ids `[]`, expected both related jobs of the owner schema `[1, 2]` | reproduced | `01268160a4` | G4 |
| 02-06 | PATH-04 | `test/scrypath/oban/inspect_test.exs` | reports pending, retrying, failed and last succeeded jobs and ignores suspended ones | behavioral | `f50cf9b59d` | `9fcb5b0354` | R2 | 2 | pending ids `[]`, expected `[1, 2, 3]` | reproduced | `01268160a4` | G4 |
| 02-07 | PATH-04 | `test/scrypath/oban/inspect_test.exs` | keeps the newest 500 of a longer failed list and says it was cut | behavioral | `f50cf9b59d` | `9fcb5b0354` | R2 | 2 | 0 failed jobs reported with 501 discarded rows in the table | reproduced | `01268160a4` | G4 |
| 02-08 | PATH-04 | `test/scrypath/oban/inspect_test.exs` | an instance on an engine other than Basic or Lite is not observed | behavioral | `f50cf9b59d` | `9fcb5b0354` | R2 | 2 | a Dolphin instance reported as an observed, empty queue | reproduced | `01268160a4` | G4 |
| 02-09 | PATH-04 | `test/scrypath/oban/inspect_test.exs` | an instance in inline testing mode counts as observed | behavioral | `f50cf9b59d` | `9fcb5b0354` | R2 | 2 | failed ids `[]` with a discarded job in the table | reproduced | `01268160a4` | G4 |
| 02-10 | PATH-04 | `test/scrypath/oban/inspect_test.exs` | a nil oban_inspector and a nil oban_jobs fall through to the table | behavioral | `f50cf9b59d` | `9fcb5b0354` | R2 | 2 | `Protocol.UndefinedError`: `oban_jobs: nil` was enumerated | reproduced | `01268160a4` | G5 |
| 02-11 | PATH-04 | `test/scrypath/oban/inspect_test.exs` | a longer pending list is cut and named | behavioral | `f50cf9b59d` | `9fcb5b0354` | R2 | 2 | 0 pending jobs reported with 501 available rows | reproduced | `01268160a4` | G5 |
| 02-12 | PATH-04 | `test/scrypath/oban/inspect_test.exs` | the last success is read inside the newest 100,000 ids | behavioral | `f50cf9b59d` | `9fcb5b0354` | R2 | 2 | `last_succeeded` nil with a completed job inside the window | reproduced | `01268160a4` | G5 |
| 02-13 | PATH-04 | `test/scrypath/oban/inspect_test.exs` | reads one state at a time, never suspended, and counts a job that moves once | behavioral | `f50cf9b59d` | `9fcb5b0354` | R2 | 2 | retrying ids `[]`: no state was read | reproduced | `01268160a4` | G5 |
| 02-14 | PATH-04 | `test/scrypath/oban/inspect_test.exs` | a retry built from the safe args enqueues the same ids | absent feature | `f50cf9b59d` | `9fcb5b0354` | R2 | 2 | no row to retry (`{:ok, []}`); the retry rule is observable only once rows are read | absent, not counted | `01268160a4` | G5 |
| 02-15 | PATH-04 | `test/scrypath/oban/inspect_postgres_test.exs` | returns a discarded upsert job from the prefixed table | behavioral | `f50cf9b59d` | `9fcb5b0354` | R2 | 2 | `{:ok, []}` with the job in `jobs.oban_jobs` | reproduced | `01268160a4` | G7 |
| 02-16 | PATH-04 | `test/scrypath/oban/inspect_postgres_test.exs` | reads pending, retrying and completed jobs on Postgres | behavioral | `f50cf9b59d` | `9fcb5b0354` | R2 | 2 | pending ids `[]`, expected the available job | reproduced | `01268160a4` | G7 |
| 02-17 | PATH-04 | `test/scrypath/operator/status_test.exs` | a hand-built status carries the queue read keys with defaults | absent feature | `f50cf9b59d` | `9fcb5b0354` | R2 | 2 | the queue section has no `not_observed_reason`, `truncated?` or `truncated_lists` | absent, not counted | `01268160a4` | G5 |
| 02-18 | PATH-04 | `test/scrypath/operator/status_test.exs` | inline and manual status say the queue was not observed because of the sync mode | absent feature | `f50cf9b59d` | `9fcb5b0354` | R2 | 2 | no `not_observed_reason: :sync_mode` key | absent, not counted | `01268160a4` | G5 |
| 02-19 | PATH-04 | `test/scrypath/operator/status_test.exs` | an inspector's queue answer is observed, gives no reason and is not marked cut | absent feature | `f50cf9b59d` | `9fcb5b0354` | R2 | 2 | no reason or truncation keys on an inspector's answer | absent, not counted | `01268160a4` | G5 |
| 02-20 | PATH-04 | `test/scrypath/oban/inspect_test.exs` | errors when no instance is running, even though Meilisearch has a failed task | behavioral | `f50cf9b59d` | `9fcb5b0354` | R2 | 2 | `{:ok, [meilisearch row]}` with the queue unread | reproduced | `4e86f1ab5a` | G5 |
| 02-21 | PATH-04 | `test/scrypath/oban/inspect_test.exs` | errors with the reason for an unsupported engine | behavioral | `f50cf9b59d` | `9fcb5b0354` | R2 | 2 | `{:ok, []}` for a Dolphin instance | reproduced | `4e86f1ab5a` | G5 |
| 02-22 | PATH-04 | `test/scrypath/oban/inspect_test.exs` | the detailed call keeps the Meilisearch rows and says the queue was not read | absent feature | `f50cf9b59d` | `9fcb5b0354` | R2 | 2 | `%FailedSyncWorkInspection{}` has no `queue` map | absent, not counted | `4e86f1ab5a` | G5 |
| 02-23 | PATH-04 | `test/scrypath/oban/inspect_test.exs` | the detailed call over a read queue says so and names a cut list | behavioral | `f50cf9b59d` | `9fcb5b0354` | R2 | 2 | 0 entries with 501 discarded rows | reproduced | `4e86f1ab5a` | G5 |
| 02-24 | PATH-04 | `test/scrypath/oban/inspect_test.exs` | a success older than the newest 100,000 ids is not read and the history says partial | absent feature | `f50cf9b59d` | `9fcb5b0354` | R2 | 2 | no `truncated?` key to say the history is partial | absent, not counted | `4e86f1ab5a` | G5 |
| 02-25 | PATH-04 | `test/scrypath/oban/inspect_test.exs` | an exhausted time budget returns the timeout error | absent feature | `f50cf9b59d` | `9fcb5b0354` | R2 | 2 | `{:ok, status}`: there is no read budget | absent, not counted | `4e86f1ab5a` | G5 |
| 02-26 | PATH-04 | `test/scrypath/oban/inspect_test.exs` | a stopped repo is a read error that carries no exception message | behavioral | `f50cf9b59d` | `9fcb5b0354` | R2 | 2 | `{:ok, status}` with an observed empty queue while the repo is not running | reproduced | `4e86f1ab5a` | G5 |
| 02-27 | PATH-04 | `test/scrypath/oban/inspect_test.exs` | a missing oban_jobs table is a read error | behavioral | `f50cf9b59d` | `9fcb5b0354` | R2 | 2 | `{:ok, status}` with an observed empty queue and no `oban_jobs` table | reproduced | `4e86f1ab5a` | G5 |
| 02-28 | PATH-04 | `test/scrypath/oban/inspect_test.exs` | an exit while reading is a read error | behavioral | `f50cf9b59d` | `9fcb5b0354` | R2 | 2 | `{:ok, status}` while the repo exits on every query | reproduced | `4e86f1ab5a` | G5 |
| 02-29 | PATH-04 | `test/scrypath/oban/inspect_test.exs` | returns only the safe args keys and the first line of the last error | absent feature | `f50cf9b59d` | `9fcb5b0354` | R2 | 2 | no row (`{:ok, []}`); the field rules are observable only once rows are read | absent, not counted | `4e86f1ab5a` | G5 |
| 02-30 | PATH-04 | `test/scrypath/oban/inspect_postgres_test.exs` | a missing table is a read error carrying the Postgres code | behavioral | `f50cf9b59d` | `9fcb5b0354` | R2 | 2 | `{:ok, status}` with the prefixed table dropped | reproduced | `4e86f1ab5a` | G7 |
| 02-31 | PATH-04 | `test/scrypath/oban/inspect_postgres_test.exs` | a cancelled statement is reported as a timeout | absent feature | `f50cf9b59d` | `9fcb5b0354` | R2 | 2 | `{:ok, status}`: nothing was queried, so no timeout exists to report | absent, not counted | `4e86f1ab5a` | G7 |
| 02-32 | PATH-04 | `test/scrypath/operator/failed_work_test.exs` | a hand-built inspection defaults to an observed, complete queue | absent feature | `f50cf9b59d` | `9fcb5b0354` | R2 | 2 | `%FailedSyncWorkInspection{}` has no `queue` key | absent, not counted | `4e86f1ab5a` | G5 |
| 02-33 | PATH-04 | `test/scrypath/operator/failed_work_test.exs` | manual mode says the queue was not observed because of the sync mode | absent feature | `f50cf9b59d` | `9fcb5b0354` | R2 | 2 | no `queue` map on the detailed result | absent, not counted | `4e86f1ab5a` | G5 |
| 02-34 | PATH-04 | `test/scrypath/operator/failed_work_test.exs` | an inspector's rows come with an observed queue | absent feature | `f50cf9b59d` | `9fcb5b0354` | R2 | 2 | no `queue` map on the detailed result | absent, not counted | `4e86f1ab5a` | G5 |
| 02-35 | PATH-06 (lead 3) | `test/scrypath/mix_tasks/operator_tasks_test.exs` | scrypath.retry retries the Oban job when a Meilisearch task has the same id | behavioral | `f50cf9b59d` | `9fcb5b0354` | R2 | 2 | `(Mix.Error) scrypath.retry failed: not_retryable` | reproduced | `4e86f1ab5a` | G5 |
| 02-36 | PATH-06 (lead 3) | `test/scrypath/mix_tasks/operator_tasks_test.exs` | the one retryable row wins whatever the order | behavioral | `f50cf9b59d` | `9fcb5b0354` | R2 | 2 | the Meilisearch row was returned instead of the retryable Oban row | reproduced | `4e86f1ab5a` | G5 |
| 02-37 | PATH-06 (lead 3) | `test/scrypath/mix_tasks/operator_tasks_test.exs` | two retryable rows with one id raise and name both sources | behavioral | `f50cf9b59d` | `9fcb5b0354` | R2 | 2 | `Expected exception Mix.Error but nothing was raised` | reproduced | `4e86f1ab5a` | G5 |
| 02-38 | PATH-04 | `test/scrypath/mix_tasks/operator_tasks_test.exs` | scrypath.status says the queue was not observed and gives unknown counts | behavioral | `f50cf9b59d` | `9fcb5b0354` | R2 | 2 | printed `Queue observed: yes` and zero counts with no running instance | reproduced | `65ea637b76` | G6 |
| 02-39 | PATH-04 | `test/scrypath/mix_tasks/operator_tasks_test.exs` | scrypath.failed keeps the Meilisearch rows and says the queue was not observed | behavioral | `f50cf9b59d` | `9fcb5b0354` | R2 | 2 | the failed list never mentions the unread queue | reproduced | `65ea637b76` | G6 |
| 02-40 | PATH-04 | `test/scrypath/mix_tasks/operator_tasks_test.exs` | scrypath.reconcile says the queue was not observed | behavioral | `f50cf9b59d` | `9fcb5b0354` | R2 | 2 | the report never mentions the unread queue | reproduced | `65ea637b76` | G6 |
| 02-41 | PATH-04 | `test/scrypath/mix_tasks/operator_tasks_test.exs` | scrypath.retry says the queue was not observed when it finds no row | behavioral | `f50cf9b59d` | `9fcb5b0354` | R2 | 2 | message was only `no failed work found for id 999` | reproduced | `65ea637b76` | G6 |
| 02-42 | PATH-04 | `test/scrypath/mix_tasks/operator_tasks_test.exs` | scrypath.status says when the queue history it read is complete | absent feature | `f50cf9b59d` | `9fcb5b0354` | R2 | 2 | no `Queue history:` line | absent, not counted | `65ea637b76` | G6 |
| 02-43 | PATH-04 | `test/scrypath/mix_tasks/operator_tasks_test.exs` | a cut queue list prints its count with a plus and the history as partial | absent feature | `f50cf9b59d` | `9fcb5b0354` | R2 | 2 | printed `Queue pending: 500` for a list marked cut | absent, not counted | `65ea637b76` | G6 |
| 02-44 | PATH-04 | `test/scrypath/mix_tasks/operator_tasks_test.exs` | each not-observed reason has plain wording | absent feature | `f50cf9b59d` | `9fcb5b0354` | R2 | 2 | printed `Queue observed: no` without a reason | absent, not counted | `65ea637b76` | G6 |
| 02-45 | PATH-04 | `test/scrypath/mix_tasks/operator_tasks_test.exs` | scrypath.failed --json carries a queue object | absent feature | `f50cf9b59d` | `9fcb5b0354` | R2 | 2 | the JSON document has no `queue` key | absent, not counted | `65ea637b76` | G6 |
| 02-46 | PATH-04 | `test/scrypath/mix_tasks/operator_tasks_test.exs` | a failed queue read prints a readable message | absent feature | `f50cf9b59d` | `9fcb5b0354` | R2 | 2 | the message was the inspected error tuple | absent, not counted | `65ea637b76` | G6 |
| 02-47 | PATH-04 | `test/scrypath/mix_tasks/operator_tasks_test.exs` | a not-observed error prints a readable message | absent feature | `f50cf9b59d` | `9fcb5b0354` | R2 | 2 | the message was the inspected error tuple | absent, not counted | `65ea637b76` | G6 |

### Guards and negative controls (pass on the red tree)

| Test file | Test | Label |
|---|---|---|
| `test/scrypath/oban/inspect_test.exs` | an oban_inspector answers instead of the table | guard |
| `test/scrypath/oban/inspect_test.exs` | an oban_jobs list, even an empty one, answers instead of the table | guard |
| `test/scrypath/oban/inspect_test.exs` | inline and manual mode never read the table | guard |
| `test/scrypath/oban/inspect_postgres_test.exs` | the repo rejects a query Oban did not mark | negative control |
| `test/scrypath/operator/status_test.exs` | oban mode reports queue state separately from backend state, and the other tests that were already there (an explicit inspector is unchanged) | guard |
| `test/scrypath/operator/failed_work_test.exs` | the tests that were already there, all with an explicit inspector or a mode without a queue | guard |
| `test/scrypath/mix_tasks/operator_tasks_test.exs` | with no retryable row the first match is kept | guard |
| `test/scrypath/mix_tasks/operator_tasks_test.exs` | scrypath.status keeps its queue lines in manual mode | guard |

### Screen rows (D-33)

These are follow-on states, not base defects: on the base head the library never reported an Oban queue as
unread, so the screens could not reach them. They show what the screens claimed once it did. Red SHA is the
test-only commit `test(199-02): ScrypathOps screens misreport an Oban queue that was not read`, which holds
the screen tests and one test stub on top of the new library, with the screens unchanged.

S1, run on that committed tree from `scrypath_ops/`:

```bash
PGPORT=5434 mix test test/scrypath_ops_web/live/posture_live_test.exs \
  test/scrypath_ops_web/live/control_room_live_test.exs \
  test/scrypath_ops_web/live/failed_sync_live_test.exs \
  test/scrypath_ops_web/live/sync_drift_live_test.exs
```

Result on `4abfc00428`: exit 2, 179 tests, 8 failures, no compile error.

G8 is S1 plus `test/scrypath_ops/fixtures_round_trip_test.exs`, `test/scrypath_ops/fixtures_check_test.exs`
and `test/scrypath_ops_web/copy_rules_contract_test.exs`: green on `9544c48250`, 265 tests, 0 failures.

| ID | Requirement | Test file | Test | Kind | Base SHA | Red SHA | Command | Exit | Trimmed failing assertion | Verdict | Fix SHA | Green command |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 02-S1 | PATH-04 | `scrypath_ops/test/scrypath_ops_web/live/control_room_live_test.exs` | the verdict does not say no failed sync jobs were found | follow-on screen state | `f50cf9b59d` | `4abfc00428` | S1 | 2 | no `No failed Meilisearch tasks found` verdict: the control room still said no sync failures were found | shown, not counted | `9544c48250` | G8 |
| 02-S2 | PATH-04 | `scrypath_ops/test/scrypath_ops_web/live/posture_live_test.exs` | the row says Not observed, never Queue not used, and jobs are not called clear | follow-on screen state | `f50cf9b59d` | `4abfc00428` | S1 | 2 | the page said `Queue not used` for a queue that was not read | shown, not counted | `9544c48250` | G8 |
| 02-S3 | PATH-04 | `scrypath_ops/test/scrypath_ops_web/live/posture_live_test.exs` | evidence retained from a check that did not read the queue says Not observed | follow-on screen state | `f50cf9b59d` | `4abfc00428` | S1 | 2 | conditions `["Not checked"]` only: the retained queue evidence read `Queue not used` | shown, not counted | `9544c48250` | G8 |
| 02-S4 | PATH-04 | `scrypath_ops/test/scrypath_ops_web/live/posture_live_test.exs` | each Oban queue error renders its own sentence | follow-on screen state | `f50cf9b59d` | `4abfc00428` | S1 | 2 | only the generic sentence about an unreadable source | shown, not counted | `9544c48250` | G8 |
| 02-S5 | PATH-04 | `scrypath_ops/test/scrypath_ops_web/live/failed_sync_live_test.exs` | each Oban queue error renders as a load error | follow-on screen state | `f50cf9b59d` | `4abfc00428` | S1 | 2 | the not-observed error had no sentence of its own | shown, not counted | `9544c48250` | G8 |
| 02-S6 | PATH-04 | `scrypath_ops/test/scrypath_ops_web/live/failed_sync_live_test.exs` | failed Meilisearch tasks stay listed, and a schema with none says the queue was not read | follow-on screen state | `f50cf9b59d` | `4abfc00428` | S1 | 2 | a schema with an unread queue and no rows showed no panel at all | shown, not counted | `9544c48250` | G8 |
| 02-S7 | PATH-04 | `scrypath_ops/test/scrypath_ops_web/live/failed_sync_live_test.exs` | with no rows it is a partial result, never an empty success | follow-on screen state | `f50cf9b59d` | `4abfc00428` | S1 | 2 | the page showed an empty success with the queue unread | shown, not counted | `9544c48250` | G8 |
| 02-S8 | PATH-04 | `scrypath_ops/test/scrypath_ops_web/live/sync_drift_live_test.exs` | the sync check says waiting and failed jobs are unknown | follow-on screen state | `f50cf9b59d` | `4abfc00428` | S1 | 2 | the page said `This sync mode has no queue to check.` | shown, not counted | `9544c48250` | G8 |

Guards that already pass on `4abfc00428` (the screens rendered these without crashing): the control room and
Sync and index cases that render each new error, and `inline mode with no rows is still an empty success` on
Failed sync. On Sync and index the detailed failed-work call cannot be told apart from the plain one by a
rendered state (both leave a prepared-target check unconfirmed when the queue is unread), so it has no red
row; the existing prepared-target tests cover the read.

## 199-03

- Base SHA (branch head before the plan): `98a7e7fc0a149a59e912f650ec172338330f38dd`
- Red SHA (`test(199-03): long task history fails on current code`): `9d8c20ae2b1b321b80926c24b12b69ef0777b6ff`
- Fix SHAs: `d107222d863a87853b8b27a6f0a31000f8cd0db6` (the four-window read, wired through status; `git merge-base --is-ancestor
  9d8c20ae2b d107222d86` exits 0). `812097eb35` (failed work, reconcile, Mix output and guides; the same ancestor check exits
  0). `33255258` (fixtures and ScrypathOps; the
  same ancestor check exits 0) has no red row: it carries the fixtures and screens along with the library
  change. `812097eb35` also adds one assertion to the live test (the detailed result's `backend` flag), which
  the red commit left out so that the first fix could turn the live describe green

Last code head of the plan: `2f768709`. After `33255258` it changes only the root task fake (the red commit's
version failed strict Credo), two guides and the fixtures README. On that head these passed: `mix
verify.core --exclude integration --exclude docs_contract` (6 properties, 1475 tests, 0 failures, 130
excluded; docs and the build without Oban), the keyed `mix verify.backend` with Postgres (live files 6, 7, 1,
1 and 10 tests; Postgres 1 property and 15 tests, plus 5), the docs, README and release contract tests (288
tests, 3 excluded), `mix verify.package` (146 tests), Dialyzer (0 errors) and nine focused ScrypathOps files
(336 tests). `PGPORT=5434 mix verify.ops_ui` started on `33255258` and passed (dependency boundary 3 tests;
ScrypathOps 2 doctests and 839 tests); `35faec7c` and `89cb2fe9` were committed while it ran.

### Runs on the unfixed code

U3 is the six test files of the plan's red check, run from the repository root on the base head plus these
test changes, before the red commit, with a keyed Meilisearch 1.15.2 on `127.0.0.1:7700`: exit 2, 108
tests, 29 failures, no compile error and no warning.

```bash
export ASDF_ELIXIR_VERSION=1.19.0-otp-28 ASDF_ERLANG_VERSION=28.5
SCRYPATH_INTEGRATION=1 SCRYPATH_MEILISEARCH_URL=http://127.0.0.1:7700 \
  SCRYPATH_MEILISEARCH_API_KEY=ci-only-throwaway-master-key mix test \
  test/scrypath/meilisearch/tasks_test.exs test/scrypath/operator/status_test.exs \
  test/scrypath/operator/failed_work_test.exs test/scrypath/operator/reconcile_test.exs \
  test/scrypath/mix_tasks/operator_tasks_test.exs test/scrypath/live_operator_verification_test.exs
```

The shared task fake `test/support/meilisearch_task_history.ex` answers like the server (filtered by index,
type and status, newest first, cut to `limit`, with `total` and `next`). Its scripted form returns answers a
consistent server would not give, for the planted cases.

### Red check R3

The plan's check, run from the repository root on a committed tree with the keyed `p199-meili` up. It refuses
a dirty `lib/` and any tracked change outside `lib/`, `.planning/` and `.impeccable/` since the red commit,
swaps only `lib/` back to the red commit with `git restore --source=<red> --staged --worktree -- lib`, runs
the six files above with the keyed environment, and restores `lib/` from `HEAD`.

Result on `d107222d86`: the check exited 0; the run on the red tree exited 2 with 108 tests, 29 assertion failures
and no compile error, every one of the six files had a located failure, and `lib/` was restored. Every red
row below names one of those numbered failures.

### Green commands

| ID | Command | Result |
|---|---|---|
| G9 | `mix test test/scrypath/meilisearch/tasks_test.exs test/scrypath/operator/status_test.exs`, then `KEYED mix test test/scrypath/live_operator_verification_test.exs --only describe:"history past 1,000 tasks"`, then the six files of U3 | green on `d107222d86`: 34 tests and 3 tests, 0 failures; the six files ran 108 tests with 13 failures, each a row fixed by a later commit |
| G10 | `mix test test/scrypath/operator test/scrypath/meilisearch test/scrypath/mix_tasks/operator_tasks_test.exs test/scrypath/docs_contract_test.exs`, then the six files of U3 with the keyed environment | green on `812097eb35`: 277 tests (1 excluded) and 108 tests, 0 failures |

### Red rows

| ID | Requirement | Test file | Test | Kind | Base SHA | Red SHA | Command | Exit | Trimmed failing assertion | Verdict | Fix SHA | Green command |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 03-01 | PATH-05 | `test/scrypath/live_operator_verification_test.exs` | status, failed work and reconcile return one older failure above 1,200 additions | behavioral | `98a7e7fc0a` | `9d8c20ae2b` | R3 | 2 | #29: live server, 1 failure then 1,200 additions: `sync_status/2` returned `{:task_history_truncated, %{limit: 1000, ...}}` | reproduced | `d107222d86` | G9 |
| 03-02 | PATH-05 | `test/scrypath/live_operator_verification_test.exs` | a key scoped to other indexes gets an error, never an empty history | behavioral | `98a7e7fc0a` | `9d8c20ae2b` | R3 | 2 | #28: live server: `sync_status/2` returned ok with empty pending and failed lists for a key that cannot see the index | reproduced | `d107222d86` | G9 |
| 03-03 | PATH-05 | `test/scrypath/operator/status_test.exs` | status returns the older failure and flags the history partial | behavioral | `98a7e7fc0a` | `9d8c20ae2b` | R3 | 2 | #12: `sync_status/2` returned `{:task_history_truncated, %{limit: 1000, ...}}` | reproduced | `d107222d86` | G9 |
| 03-04 | PATH-05 | `test/scrypath/operator/failed_work_test.exs` | the detailed result returns the older failure and says the history is partial | behavioral | `98a7e7fc0a` | `9d8c20ae2b` | R3 | 2 | #27: the detailed `failed_sync_work/2` returned `{:task_history_truncated, %{limit: 1000, ...}}` | reproduced | `812097eb35` | G10 |
| 03-05 | PATH-05 | `test/scrypath/operator/failed_work_test.exs` | the plain list returns the older failure | behavioral | `98a7e7fc0a` | `9d8c20ae2b` | R3 | 2 | #25: the plain `failed_sync_work/2` returned `{:task_history_truncated, %{limit: 1000, ...}}` | reproduced | `d107222d86` | G9 |
| 03-06 | PATH-05 | `test/scrypath/operator/reconcile_test.exs` | reconcile returns the older failure, flags its status and keeps the counts shape | behavioral | `98a7e7fc0a` | `9d8c20ae2b` | R3 | 2 | #1: `reconcile_sync/2` returned `{:task_history_truncated, %{limit: 1000, ...}}` | reproduced | `d107222d86` | G9 |
| 03-07 | PATH-05 | `test/scrypath/meilisearch/tasks_test.exs` | 1,001 newer cancelled tasks never hide one older failure | behavioral | `98a7e7fc0a` | `9d8c20ae2b` | R3 | 2 | #9: the read returned `{:task_history_truncated, %{limit: 1000, ...}}`, so the failure was never seen | reproduced | `d107222d86` | G9 |
| 03-08 | PATH-05 | `test/scrypath/meilisearch/tasks_test.exs` | each window follows next until it reaches its cap | behavioral | `98a7e7fc0a` | `9d8c20ae2b` | R3 | 2 | #4: the read returned `{:task_history_truncated, %{limit: 2, ...}}` instead of the two newest tasks | reproduced | `d107222d86` | G9 |
| 03-09 | PATH-05 | `test/scrypath/operator/failed_work_test.exs` | cancelled tasks never count toward the failed list | behavioral | `98a7e7fc0a` | `9d8c20ae2b` | R3 | 2 | #22: the detailed call returned `{:task_history_truncated, %{limit: 1000, ...}}` | reproduced | `812097eb35` | G10 |
| 03-10 | PATH-05 | `test/scrypath/meilisearch/tasks_test.exs` | a cut failed window marks the history partial and names :failed | behavioral | `98a7e7fc0a` | `9d8c20ae2b` | R3 | 2 | #6: two failures with a limit of 1: `sync_status/2` returned `{:task_history_truncated, %{limit: 1, ...}}` | reproduced | `d107222d86` | G9 |
| 03-11 | PATH-05 | `test/scrypath/operator/status_test.exs` | a cut canceled window names the failed list | behavioral | `98a7e7fc0a` | `9d8c20ae2b` | R3 | 2 | #11: two cancelled tasks with a limit of 1: `sync_status/2` returned `{:task_history_truncated, %{limit: 1, ...}}` | reproduced | `d107222d86` | G9 |
| 03-12 | PATH-05 | `test/scrypath/meilisearch/tasks_test.exs` | no read asks for index swap tasks | behavioral | `98a7e7fc0a` | `9d8c20ae2b` | R3 | 2 | #7: the one request listed `indexSwap` in `types` (note D ran the consequence on a server: pagination ends early) | reproduced | `d107222d86` | G9 |
| 03-13 | PATH-05 | `test/scrypath/meilisearch/tasks_test.exs` | a first page with no results but a total above zero is hidden history, not empty | behavioral | `98a7e7fc0a` | `9d8c20ae2b` | R3 | 2 | #8: the read returned `{:ok, []}` for a page with `total: 3` | reproduced | `d107222d86` | G9 |
| 03-14 | PATH-05 | `test/scrypath/meilisearch/tasks_test.exs` | hidden history in a later window is not reported as empty either | behavioral | `98a7e7fc0a` | `9d8c20ae2b` | R3 | 2 | #5: the read returned `{:ok, []}` | reproduced | `d107222d86` | G9 |
| 03-15 | PATH-05 | `test/scrypath/mix_tasks/operator_tasks_test.exs` | status and reconcile say a long history is partial and that both lists are complete | behavioral | `98a7e7fc0a` | `9d8c20ae2b` | R3 | 2 | #16: `mix scrypath.status` raised with `{:task_history_truncated, %{limit: 1000, ...}}` | reproduced | `812097eb35` | G10 |
| 03-16 | PATH-05 | `test/scrypath/mix_tasks/operator_tasks_test.exs` | scrypath.failed says every failed task was read when only other history was cut | behavioral | `98a7e7fc0a` | `9d8c20ae2b` | R3 | 2 | #17: `mix scrypath.failed` raised with `{:task_history_truncated, %{limit: 1000, ...}}` | reproduced | `812097eb35` | G10 |
| 03-17 | PATH-05 | `test/scrypath/mix_tasks/operator_tasks_test.exs` | a cut failed list prints its count with a plus | behavioral | `98a7e7fc0a` | `9d8c20ae2b` | R3 | 2 | #18: `mix scrypath.status` raised with `{:task_history_truncated, %{limit: 1000, ...}}` | reproduced | `812097eb35` | G10 |
| 03-18 | PATH-05 | `test/scrypath/mix_tasks/operator_tasks_test.exs` | a cut pending list prints its count with a plus | behavioral | `98a7e7fc0a` | `9d8c20ae2b` | R3 | 2 | #20: `mix scrypath.status --task-history-limit 1` raised with `{:task_history_truncated, %{limit: 1, ...}}` | reproduced | `812097eb35` | G10 |
| 03-19 | PATH-05 | `test/scrypath/mix_tasks/operator_tasks_test.exs` | scrypath.failed --json carries a backend object | behavioral | `98a7e7fc0a` | `9d8c20ae2b` | R3 | 2 | #19: `mix scrypath.failed --json` raised with `{:task_history_truncated, %{limit: 1000, ...}}` | reproduced | `812097eb35` | G10 |
| 03-20 | PATH-05 | `test/scrypath/meilisearch/tasks_test.exs` | a task that finishes between two window requests appears exactly once | absent feature | `98a7e7fc0a` | `9d8c20ae2b` | R3 | 2 | #3: one request only, so the task is still `:processing`; there is no second window to see it finish | absent, not counted | `d107222d86` | G9 |
| 03-21 | PATH-05 | `test/scrypath/operator/reconcile_test.exs` | reindex visibility reads one task per status, whatever the history limit | absent feature | `98a7e7fc0a` | `9d8c20ae2b` | R3 | 2 | #2: the backend section has no `truncated?` or `truncated_lists`, and the four limit-1 reads do not exist | absent, not counted | `812097eb35` | G10 |
| 03-22 | PATH-05 | `test/scrypath/operator/status_test.exs` | a history that was read in full is not flagged | absent feature | `98a7e7fc0a` | `9d8c20ae2b` | R3 | 2 | #13: the backend section has no `truncated?` or `truncated_lists` | absent, not counted | `d107222d86` | G9 |
| 03-23 | PATH-05 | `test/scrypath/operator/status_test.exs` | a cut pending window stays named when its task finished before the read ended | absent feature | `98a7e7fc0a` | `9d8c20ae2b` | R3 | 2 | #10: the backend section has no `truncated?` or `truncated_lists` | absent, not counted | `d107222d86` | G9 |
| 03-24 | PATH-05 | `test/scrypath/operator/status_test.exs` | a hand-built status says its history is complete | absent feature | `98a7e7fc0a` | `9d8c20ae2b` | R3 | 2 | #14: the backend section has no `truncated?` or `truncated_lists` | absent, not counted | `d107222d86` | G9 |
| 03-25 | PATH-05 | `test/scrypath/operator/failed_work_test.exs` | a cut failed window is named even when no row is left in the list | absent feature | `98a7e7fc0a` | `9d8c20ae2b` | R3 | 2 | #26: `%FailedSyncWorkInspection{}` has no `backend` map | absent, not counted | `812097eb35` | G10 |
| 03-26 | PATH-05 | `test/scrypath/operator/failed_work_test.exs` | a history that was read in full is not flagged | absent feature | `98a7e7fc0a` | `9d8c20ae2b` | R3 | 2 | #23: `%FailedSyncWorkInspection{}` has no `backend` map | absent, not counted | `812097eb35` | G10 |
| 03-27 | PATH-05 | `test/scrypath/operator/failed_work_test.exs` | a hand-built inspection defaults to a complete backend history | absent feature | `98a7e7fc0a` | `9d8c20ae2b` | R3 | 2 | #24: `%FailedSyncWorkInspection{}` has no `backend` map | absent, not counted | `812097eb35` | G10 |
| 03-28 | PATH-05 | `test/scrypath/mix_tasks/operator_tasks_test.exs` | status and reconcile say when the backend history is complete | absent feature | `98a7e7fc0a` | `9d8c20ae2b` | R3 | 2 | #15: no `Backend history:` line | absent, not counted | `812097eb35` | G10 |
| 03-29 | PATH-05 | `test/scrypath/mix_tasks/operator_tasks_test.exs` | hidden history prints a readable message | absent feature | `98a7e7fc0a` | `9d8c20ae2b` | R3 | 2 | #21: the message was the inspected error tuple | absent, not counted | `812097eb35` | G10 |

### Guards and negative controls (pass on the red tree)

| Test file | Test | Label |
|---|---|---|
| `test/scrypath/meilisearch/tasks_test.exs` | an empty answer without a total is an empty history | negative control |
| `test/scrypath/meilisearch/tasks_test.exs` | a task outside a window's own statuses is dropped | guard |
| `test/scrypath/live_operator_verification_test.exs` | a key that includes the index reads its history | negative control |

## 199-04

- Base SHA (branch head before the plan): `3f89b38a322f5112a0dc60c603eddd01bd45f3f4`
- Red SHA (`test(199-04): reindex, primary key and promotion leads fail on current code`): `a3a687ad71457e9434aba5e28f6b3230c7964461`
- Plain check-then-delete SHA (`refactor(199-04): plain check-then-delete leftover cleanup, race evidence only`): `a5a979d4159ffee153ee44b6275a808407fbf99e`
- Fix SHAs: `ac02c81036` (primary key and first reindex), `cdc9e2e76b` (claimed leftover cleanup),
  `46b8dfed66` (reconcile by index age and the promotion block). `git merge-base --is-ancestor <red> <fix>` exits
  0 for every row.

### Runs on the unfixed code

U4 is the new and changed tests of the red commit, run from the repository root before that commit, on the
base head plus the test changes, with a keyed Meilisearch 1.15.2 on `127.0.0.1:7700` and Postgres on 5434:
the five root files exit 2 with 123 tests, 32 failures, no compile error; the ScrypathOps file exit 2 with
22 tests, 4 failures. The live case 04-32 first failed on its own setup (a failed write leaves the index
behind), which was corrected to delete the index and wait; the row quotes the run of the corrected test.

```bash
export ASDF_ELIXIR_VERSION=1.19.0-otp-28 ASDF_ERLANG_VERSION=28.5
SCRYPATH_INTEGRATION=1 SCRYPATH_MEILISEARCH_URL=http://127.0.0.1:7700 \
  SCRYPATH_MEILISEARCH_API_KEY=ci-only-throwaway-master-key mix test \
  test/scrypath/reindex_test.exs test/scrypath/meilisearch_test.exs \
  test/scrypath/operator/reconcile_test.exs test/scrypath/mix_tasks/operator_tasks_test.exs \
  test/scrypath/reindex_live_test.exs
(cd scrypath_ops && PGPORT=5434 mix test test/scrypath_ops/promotion_eligibility_test.exs)
```

### Red check R4

Task 1's check, run from the repository root on the committed head `ac02c81036` with the keyed
`p199-meili` and Postgres on 5434 up. It refuses a dirty `lib/` and any tracked change outside `lib/`,
`.planning/` and `.impeccable/` since the red commit, swaps only `lib/` back to the red commit, runs the five
root files of U4 with the keyed environment and the ScrypathOps promotion file with `PGPORT=5434`, and
restores `lib/` from `HEAD`.

Result: the check exited 0. The root run on the red tree exited 2 with 123 tests and 32 assertion failures,
the ScrypathOps run exited 2 with 22 tests and 4, with no compile error; every one of the six files had a
located failure and `lib/` was restored. The numbers in the rows are the numbered failures of that run
(`ops #` for the ScrypathOps run).

### Race check R5 (plain check-then-delete)

The race tests pass on the code as it was, because nothing was deleted then. Their failing run is against the
committed plain version `a5a979d415`, which deletes an older leftover without a claim:

```bash
mix test test/scrypath/reindex_test.exs --only describe:"concurrent rebuild guard"
```

Run on the committed tree `a5a979d415`: exit 2, 2 tests, 2 failures, no compile error. Both calls returned
`{:ok, %{cutover: true, ...}}` where the refusal `{:error, {:task_failed, task}}` was expected: in the
stale-read case the run deleted the build another run had created after the first read and cut over, and in
the held-claim case it deleted the leftover although the claim was taken. Task 2's check swaps only `lib/`
back to this commit and repeats the same command.

### Red check R6 (D-55, added after the plan summary)

D-55 narrows D-54, so rows 04-39 to 04-43 show behavior that was as designed until that decision. Red commit
`test(199-04): promotion on an unsupported Oban engine fails on current code`, `080aa16fa5`, on base
`f96c957726`. Run on the committed tree, from the repository root, with Postgres on 5434:

```bash
export ASDF_ELIXIR_VERSION=1.19.0-otp-28 ASDF_ERLANG_VERSION=28.5
(cd scrypath_ops && PGPORT=5434 mix test test/scrypath_ops/promotion_eligibility_test.exs \
  test/scrypath_ops_web/live/sync_drift_live_test.exs)
```

Result: exit 2, 88 tests, 5 failures, each an assertion failure, no compile error. The numbers in the rows are
the numbered failures of that run. `git merge-base --is-ancestor 080aa16fa5 343ab47d74` exits 0. The
`:unsupported_engine` reason in the screen tests comes from Scrypath's own queue reader with a stand-in `Oban`
module that reports `Oban.Engines.Dolphin`; no Oban Pro engine or MySQL server was run. The red commit also
took `:unsupported_engine` out of the list in the row 04-35 test, on purpose. The copy rules surface
`sync_drift.promotion_queue_not_checked` was registered in the fix commit and has no red run.

### Green commands

`KEYED` is `SCRYPATH_INTEGRATION=1 SCRYPATH_MEILISEARCH_URL=http://127.0.0.1:7700
SCRYPATH_MEILISEARCH_API_KEY=ci-only-throwaway-master-key`, with the toolchain export above.

| ID | Command | Result |
|---|---|---|
| G11 | `mix test test/scrypath/meilisearch_test.exs` and `KEYED mix test test/scrypath/reindex_live_test.exs --only describe:"fresh install"` | green on `ac02c81036`: 22 and 3 tests, 0 failures; no `index_primary_key_multiple_candidates_found` in the output |
| G11b | `mix test test/scrypath/reindex_test.exs:975 test/scrypath/reindex_test.exs:983 test/scrypath/reindex_test.exs:993` | green on `ac02c81036`: 3 tests, 0 failures |
| G12 | `mix test test/scrypath/reindex_test.exs test/scrypath/meilisearch_test.exs`, and `KEYED mix test test/scrypath/reindex_live_test.exs --only describe:"repeat reindex"` | green on `cdc9e2e76b`: 63 tests, 0 failures; the live describe ran on `6a4ff0883f` (one clause change in the age rule after it): 2 tests, 0 failures, and no index was left on the server. Race check R5 exited 0 against the same committed tree |
| G13 | `mix test test/scrypath/operator test/scrypath/mix_tasks`, the five ScrypathOps files of the Task 3 check with `PGPORT=5434`, and `KEYED mix test --include integration test/scrypath/reindex_live_test.exs` | green on the tree committed as `46b8dfed66`: 113 tests, 129 tests and 8 live tests, 0 failures; the whole ScrypathOps suite (2 doctests, 848 tests) and the keyed `live_operator_verification_test.exs` (7 tests) also passed on it |
| G16 | `PGPORT=5434 mix test` in `scrypath_ops` on the promotion eligibility, sync drift, shell contract, a11y contract and copy rules files | green on the tree committed as `343ab47d74`: 136 tests, 0 failures |

### Red rows

| ID | Requirement | Test file | Test | Kind | Base SHA | Red SHA | Command | Exit | Trimmed failing assertion | Verdict | Fix SHA | Green command |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 04-01 | PATH-07 | `test/scrypath/reindex_live_test.exs` | a schema that projects id and tenant_id syncs its first record | behavioral | `3f89b38a32` | `a3a687ad71` | R4 | 2 | #29: live server: the sync task failed with `index_primary_key_multiple_candidates_found` ('id' and 'tenant_id') | reproduced | `ac02c81036` | G11 |
| 04-02 | PATH-07 | `test/scrypath/reindex_live_test.exs` | a schema keyed by slug keeps two records as two documents | behavioral | `3f89b38a32` | `a3a687ad71` | R4 | 2 | #31: live server: the index's `primaryKey` was `"tenant_id"`, expected `"slug"` | reproduced | `ac02c81036` | G11 |
| 04-03 | PATH-07 | `test/scrypath/meilisearch_test.exs` | every client write names the document id field, :id by default | behavioral | `3f89b38a32` | `a3a687ad71` | R4 | 2 | #11: the request carried no `primaryKey` query parameter | reproduced | `ac02c81036` | G11 |
| 04-04 | PATH-07 | `test/scrypath/meilisearch_test.exs` | a write through the backend names the schema's document id field | behavioral | `3f89b38a32` | `a3a687ad71` | R4 | 2 | #15: `left: []`, `right: [{"primaryKey", "external_id"}]` | reproduced | `ac02c81036` | G11 |
| 04-05 | PATH-07 | `test/scrypath/meilisearch_test.exs` | adopter req_options params are kept, set before or after the transport option | behavioral | `3f89b38a32` | `a3a687ad71` | R4 | 2 | #14: `left: [{"source", "app"}]`: no `primaryKey` | reproduced | `ac02c81036` | G11 |
| 04-06 | PATH-07 | `test/scrypath/meilisearch_test.exs` | adopter params given as a map or with string keys still reach the server | behavioral | `3f89b38a32` | `a3a687ad71` | R4 | 2 | #12: `left: [{"source", "app"}]`: no `primaryKey` | reproduced | `ac02c81036` | G11 |
| 04-07 | PATH-07 | `test/scrypath/meilisearch_test.exs` | the document id field wins over an adopter primaryKey parameter | behavioral | `3f89b38a32` | `a3a687ad71` | R4 | 2 | #16: `left: [{"primaryKey", "slug"}]`, expected the document id field | reproduced | `ac02c81036` | G11 |
| 04-08 | PATH-08 | `test/scrypath/reindex_test.exs` | a first managed reindex with no live index creates the live index before the target | behavioral | `3f89b38a32` | `a3a687ad71` | R4 | 2 | #25: `{:error, {:task_failed, ...}}`: the swap failed with `index_not_found` | reproduced | `ac02c81036` | G11b |
| 04-09 | PATH-08 | `test/scrypath/reindex_live_test.exs` | a first managed reindex with no live index returns cutover: true | behavioral | `3f89b38a32` | `a3a687ad71` | R4 | 2 | #28: live server: the `indexSwap` task failed, "Index `..._queryable_post` not found." | reproduced | `ac02c81036` | G11 |
| 04-10 | PATH-08 | `test/scrypath/reindex_test.exs` | a live index another writer creates during that step counts as present | absent feature | `3f89b38a32` | `a3a687ad71` | R4 | 2 | #17: no live index is created at all, so the swap failed with `index_not_found` | absent, not counted | `ac02c81036` | G11b |
| 04-11 | PATH-08 | `test/scrypath/reindex_test.exs` | a second managed reindex after a successful one succeeds | behavioral | `3f89b38a32` | `a3a687ad71` | R4 | 2 | #24: `{:error, {:task_failed, ...}}` with `index_already_exists` | reproduced | `cdc9e2e76b` | G12 |
| 04-12 | PATH-08 | `test/scrypath/reindex_live_test.exs` | a second reindex directly after a successful one leaves no claim index | behavioral | `3f89b38a32` | `a3a687ad71` | R4 | 2 | #30: live server: the second `indexCreation` task failed with `index_already_exists` | reproduced | `cdc9e2e76b` | G12 |
| 04-13 | PATH-08 | `test/scrypath/reindex_test.exs` | a delete timeout keeps the claim | absent feature | `3f89b38a32` | `a3a687ad71` | R4 | 2 | #23: `left: {:error, {:timeout, _task}}`, got `index_already_exists`: no claim and no delete exist | absent, not counted | `cdc9e2e76b` | G12 |
| 04-14 | PATH-08 | `test/scrypath/reindex_test.exs` | an older leftover is deleted only while its claim is held | absent feature | `3f89b38a32` | `a3a687ad71` | R4 | 2 | #20: `index_already_exists`: no claim and no delete exist | absent, not counted | `cdc9e2e76b` | G12 |
| 04-15 | PATH-08 | `test/scrypath/reindex_test.exs` | a delete request that fails keeps the claim | absent feature | `3f89b38a32` | `a3a687ad71` | R4 | 2 | #21: `left: {:error, {:transport_error, _}}`, got `index_already_exists` | absent, not counted | `cdc9e2e76b` | G12 |
| 04-16 | PATH-08 | `test/scrypath/reindex_test.exs` | a failed delete releases the claim and returns the error | absent feature | `3f89b38a32` | `a3a687ad71` | R4 | 2 | #18: error code `index_already_exists`, expected the delete's own | absent, not counted | `cdc9e2e76b` | G12 |
| 04-17 | PATH-08 | `test/scrypath/reindex_test.exs` | a leftover that is already gone releases the claim and the run goes on | absent feature | `3f89b38a32` | `a3a687ad71` | R4 | 2 | #19: `index_already_exists`: no claim and no delete exist | absent, not counted | `cdc9e2e76b` | G12 |
| 04-18 | PATH-08 | `test/scrypath/reindex_test.exs` | a claim that cannot be deleted is logged and the run goes on | absent feature | `3f89b38a32` | `a3a687ad71` | R4 | 2 | #22: `index_already_exists`: no claim and no delete exist | absent, not counted | `cdc9e2e76b` | G12 |
| 04-19 | PATH-06 | `test/scrypath/operator/reconcile_test.exs` | reconcile_sync/2 returns a report-first view of failed work and reindex visibility | behavioral | `3f89b38a32` | `a3a687ad71` | R4 | 2 | #10: pin changed on purpose (L5): actions held `:reindex` beside the retry while a task was pending | reproduced | `46b8dfed66` | G13 |
| 04-20 | PATH-06 | `test/scrypath/mix_tasks/operator_tasks_test.exs` | scrypath.reconcile stays report-first unless an explicit action is requested | behavioral | `3f89b38a32` | `a3a687ad71` | R4 | 2 | #32: pin changed on purpose (L5): `Recommended actions: retry(ids=1001), reindex` | reproduced | `46b8dfed66` | G13 |
| 04-21 | PATH-06 | `test/scrypath/operator/reconcile_test.exs` | a prepared index older than the live index reads as cut over | behavioral | `3f89b38a32` | `a3a687ad71` | R4 | 2 | #4: `cutover: :not_started` for a target older than live (L2) | reproduced | `46b8dfed66` | G13 |
| 04-22 | PATH-06 | `test/scrypath/operator/reconcile_test.exs` | a prepared index created at the same moment as live counts as not newer | behavioral | `3f89b38a32` | `a3a687ad71` | R4 | 2 | #13: `cutover: :not_started`, expected `:completed` | reproduced | `46b8dfed66` | G13 |
| 04-23 | PATH-06 | `test/scrypath/reindex_live_test.exs` | after a reindex with cutover, reconcile reports cutover: :completed | behavioral | `3f89b38a32` | `a3a687ad71` | R4 | 2 | #27: live server: `cutover: :not_started` right after a swap (L2) | reproduced | `46b8dfed66` | G13 |
| 04-24 | PATH-06 | `test/scrypath/operator/reconcile_test.exs` | a prepared index that no longer exists is unobserved | behavioral | `3f89b38a32` | `a3a687ad71` | R4 | 2 | #2: `observed?: true` for a target that answers 404 | reproduced | `46b8dfed66` | G13 |
| 04-25 | PATH-06 | `test/scrypath/operator/reconcile_test.exs` | a pending task stays pending when the prepared index cannot be read | behavioral | `3f89b38a32` | `a3a687ad71` | R4 | 2 | #7: `observed?: true` for a target that answers 404 | reproduced | `46b8dfed66` | G13 |
| 04-26 | PATH-06 | `test/scrypath/operator/reconcile_test.exs` | a failed index read or an unreadable creation time is unobserved | behavioral | `3f89b38a32` | `a3a687ad71` | R4 | 2 | #1: `observed?: true` when an index read fails | reproduced | `46b8dfed66` | G13 |
| 04-27 | PATH-06 | `test/scrypath/operator/reconcile_test.exs` | a cut over index with nothing failed offers nothing | behavioral | `3f89b38a32` | `a3a687ad71` | R4 | 2 | #9: `cutover: :not_started`, expected `:completed` | reproduced | `46b8dfed66` | G13 |
| 04-28 | PATH-06 | `test/scrypath/operator/reconcile_test.exs` | a cut over index with failed live work offers a backfill, never a reindex | behavioral | `3f89b38a32` | `a3a687ad71` | R4 | 2 | #3: `cutover: :not_started`, expected `:completed` | reproduced | `46b8dfed66` | G13 |
| 04-29 | PATH-06 | `test/scrypath/operator/reconcile_test.exs` | a cut over index with a retryable job offers the retry and a backfill | behavioral | `3f89b38a32` | `a3a687ad71` | R4 | 2 | #5: `cutover: :not_started`, expected `:completed` | reproduced | `46b8dfed66` | G13 |
| 04-30 | PATH-06 (D-35) | `test/scrypath/operator/reconcile_test.exs` | a failed task from before the prepared index was created does not count | behavioral | `3f89b38a32` | `a3a687ad71` | R4 | 2 | #8: `task_state: :failed` from a task older than the index | reproduced | `46b8dfed66` | G13 |
| 04-31 | PATH-06 (D-35) | `test/scrypath/operator/reconcile_test.exs` | only tasks from before the creation leave the prepared index idle | behavioral | `3f89b38a32` | `a3a687ad71` | R4 | 2 | #6: `task_state: :completed` from a task older than the index | reproduced | `46b8dfed66` | G13 |
| 04-32 | PATH-06 (D-35) | `test/scrypath/reindex_live_test.exs` | a failed task older than the prepared index does not mark it failed | behavioral | `3f89b38a32` | `a3a687ad71` | R4 | 2 | #26: live server: `task_state: :failed` after a clean rebuild on a name with an old failed task | reproduced | `46b8dfed66` | G13 |
| 04-33 | PATH-06 | `scrypath_ops/test/scrypath_ops/promotion_eligibility_test.exs` | a prepared index that is not newer than live blocks ahead of its failed work | behavioral | `3f89b38a32` | `a3a687ad71` | R4 | 2 | ops #4: `right: {:blocked, :failed_work}`, expected `:prepared_index_not_newer` | reproduced | `46b8dfed66` | G13 |
| 04-34 | PATH-06 | `scrypath_ops/test/scrypath_ops/promotion_eligibility_test.exs` | known task and cutover enums keep their existing outcomes | behavioral | `3f89b38a32` | `a3a687ad71` | R4 | 2 | ops #2: pin changed on purpose (L2): `cutover: :completed` evaluated to `:eligible` | reproduced | `46b8dfed66` | G13 |
| 04-35 | PATH-06 (D-54) | `scrypath_ops/test/scrypath_ops/promotion_eligibility_test.exs` | an Oban queue that was not read blocks promotion | behavioral | `3f89b38a32` | `a3a687ad71` | R4 | 2 | ops #1: `evaluate/1` returned `:eligible` with `observed?: false`, reason `:no_running_instance` | reproduced | `46b8dfed66` | G13 |
| 04-36 | PATH-06 (D-54) | `scrypath_ops/test/scrypath_ops/promotion_eligibility_test.exs` | a queue section that does not say it was read blocks promotion | behavioral | `3f89b38a32` | `a3a687ad71` | R4 | 2 | ops #3: `evaluate/1` returned `:eligible` for a queue section without `observed?` | reproduced | `46b8dfed66` | G13 |
| 04-37 | PATH-08 | `test/scrypath/reindex_test.exs` | a run holding an old read never deletes the index another run built meanwhile | behavioral (plain version only) | `3f89b38a32` | `a5a979d415` | R5 | 2 | #1: the call returned `{:ok, %{cutover: true}}`: the other run's new build was deleted and replaced | guard: passes on the base, fails on the plain version, not counted | `cdc9e2e76b` | G12 |
| 04-38 | PATH-08 | `test/scrypath/reindex_test.exs` | a held claim leaves the target untouched and refuses as before | behavioral (plain version only) | `3f89b38a32` | `a5a979d415` | R5 | 2 | #2: the call returned `{:ok, %{cutover: true}}`: the leftover was deleted although its claim was held | guard: passes on the base, fails on the plain version, not counted | `cdc9e2e76b` | G12 |
| 04-39 | PATH-06 (D-55) | `scrypath_ops/test/scrypath_ops/promotion_eligibility_test.exs` | a queue not read because the Oban engine is not supported leaves promotion available | behavioral | `f96c957726` | `080aa16fa5` | R6 | 2 | #2: `left: :eligible`, `right: {:blocked, :oban_queue_not_observed}` | reproduced | `343ab47d74` | G16 |
| 04-40 | PATH-06 (D-55) | `scrypath_ops/test/scrypath_ops/promotion_eligibility_test.exs` | the checks after the queue still block on an unsupported Oban engine | behavioral | `f96c957726` | `080aa16fa5` | R6 | 2 | #1: `left: {:blocked, :reconcile_not_current}`, `right: {:blocked, :oban_queue_not_observed}` | reproduced | `343ab47d74` | G16 |
| 04-41 | PATH-06 (D-55) | `scrypath_ops/test/scrypath_ops_web/live/sync_drift_live_test.exs` | the screen says the queue was not checked and never calls the checks clear | absent feature | `f96c957726` | `080aa16fa5` | R6 | 2 | #3: no `#index-promotion [data-status-kind='warning']` with "Promotion available, queue not checked" | absent, not counted | `343ab47d74` | G16 |
| 04-42 | PATH-06 (D-55) | `scrypath_ops/test/scrypath_ops_web/live/sync_drift_live_test.exs` | the operator can confirm the promotion and the swap is sent | behavioral | `f96c957726` | `080aa16fa5` | R6 | 2 | #5: no `button#promote-target-index:not([disabled])` | reproduced | `343ab47d74` | G16 |
| 04-43 | PATH-06 (D-55) | `scrypath_ops/test/scrypath_ops_web/live/sync_drift_live_test.exs` | a settings difference still blocks with its own reason | behavioral | `f96c957726` | `080aa16fa5` | R6 | 2 | #4: no "Resolve contract differences first." under `#index-promotion`: the unread queue answered first | reproduced | `343ab47d74` | G16 |

### Guards and negative controls (pass on the red tree)

| Test file | Test | Label |
|---|---|---|
| `test/scrypath/reindex_test.exs` | a run holding an old read never deletes the index another run built meanwhile | guard (race; red only against the plain check-then-delete commit, row 04-37) |
| `test/scrypath/reindex_test.exs` | a held claim leaves the target untouched and refuses as before | guard (race; red only against the plain check-then-delete commit, row 04-38) |
| `test/scrypath/reindex_test.exs` | a leftover newer than the live index is refused and kept | guard (refusal) |
| `test/scrypath/reindex_test.exs` | a leftover with a missing creation time is refused and kept | guard (refusal) |
| `test/scrypath/reindex_test.exs` | a leftover with an unreadable creation time is refused and kept | guard (refusal) |
| `test/scrypath/reindex_test.exs` | a live index with no creation time keeps the leftover | guard (refusal) |
| `test/scrypath/reindex_test.exs` | an older index named by target_index: is never deleted | guard (refusal) |
| `test/scrypath/reindex_test.exs` | target_index: equal to the live index is never deleted | guard (refusal) |
| `test/scrypath/reindex_test.exs` | with no live index before the run nothing is deleted | guard (refusal) |
| `test/scrypath/reindex_test.exs` | cutover?: false creates no live index | guard |
| `test/scrypath/reindex_live_test.exs` | a leftover created after the live index is refused and still exists | guard (refusal, live) |
| `test/scrypath/reindex_live_test.exs` | with cutover?: false it stays :not_started | negative control (live) |
| `test/scrypath/operator/reconcile_test.exs` | a prepared index newer than live has not been cut over | negative control |
| `test/scrypath/operator/reconcile_test.exs` | a failed task enqueued at or after the creation counts | guard |
| `test/scrypath/operator/reconcile_test.exs` | a task with a missing or unreadable enqueue time counts | guard |
| `test/scrypath/operator/reconcile_test.exs` | no index is read when the prepared index has no task history | guard |
| `scrypath_ops/test/scrypath_ops/promotion_eligibility_test.exs` | a sync mode that does not use the queue stays promotable | negative control (D-54) |
| `scrypath_ops/test/scrypath_ops/promotion_eligibility_test.exs` | known failed work keeps its own reason when the queue was not read | guard (D-54) |
| `scrypath_ops/test/scrypath_ops/promotion_eligibility_test.exs` | an Oban queue that was not read blocks promotion | guard (D-55, on its red commit `080aa16fa5`): `:no_running_instance`, `:oban_not_available`, an unrecognized reason and no reason stay blocked |
| `scrypath_ops/test/scrypath_ops/promotion_eligibility_test.exs` | a queue section that does not say it was read blocks promotion | guard (D-55, on `080aa16fa5`) |
| `scrypath_ops/test/scrypath_ops/promotion_eligibility_test.exs` | guard: known pending, failed and not-newer work still blocks on an unsupported engine | guard (D-55, on `080aa16fa5`) |
| `scrypath_ops/test/scrypath_ops_web/live/sync_drift_live_test.exs` | guard: known failed work still blocks, and the notice and flash say why | guard (D-55, on `080aa16fa5`) |
| `test/scrypath/live_operator_verification_test.exs` | reconcile_sync/2 reports target-index visibility without mutating the live index by default | guard; its setup now creates the live index first, because a report without one is unobserved |

### Live cases added after the red commit

Two live cases the plan asks for were not in the red commit. They were added in `e1f7b9ae16`, after the fixes,
so they are not D-43 rows. Their failing run is by hand against an extracted copy of the red commit
`a3a687ad71` with only the two cases added (`--only describe:"fresh install"`, keyed 1.15.2): exit 2, 5 tests,
5 failures, the three original cases and these two.

| Test file | Test | Failure on the unfixed code |
|---|---|---|
| `test/scrypath/reindex_live_test.exs` | a keyless empty index accepts the first write and takes the document id as its key | the write failed with `index_primary_key_multiple_candidates_found` |
| `test/scrypath/reindex_live_test.exs` | a schema keyed by slug keeps both documents when the later record syncs first | the index's `primaryKey` was `"tenant_id"` |

### Plan-level runs

| ID | Command | Result |
|---|---|---|
| G14 | keyed `mix verify.backend` with Postgres | green on `58a551ff25` and again on `5ee52f246e`: live files 6, 7, 1, 1 and 10 tests, then `reindex_live_test.exs` with 8 on the first head and 10 on the second; Postgres 1 property and 15 tests, plus 5 |
| G15 | `PGPORT=5434 mix verify.ops_ui` | green on `58a551ff25`: dependency boundary 3 tests; ScrypathOps 2 doctests and 848 tests, 0 failures |
| G17 | `PGPORT=5434 mix verify.ops_ui`, after the D-55 change | green on `822acaeeb4`: dependency boundary 3 tests; ScrypathOps 2 doctests and 855 tests, 0 failures |


### Harness-closed contract test (199.1 close-out)

`test/release/guide_harness_contract_test.exs` (untagged, static, no server) reads the guide live test's source and fails when its harness gains anything beyond the closed list (rename `MyApp`, repo and `posts` table, the two environment variables, `index_prefix`). Each helper may call only the functions it calls today, guide text may reach `Code.eval_string`, `Guides.compile!` and the config reader only through a fence plus `Guides.rename`, the config literals and the single `put_in` path are exact, and `Guides.rename` changes only `MyApp` in the fences the run uses.

Planted cases, each applied to the real live test file, run, then restored with `git restore`:

| Plant | Result |
|---|---|
| extra `meilisearch_api_key` put into the config | 1 failure (closed-list check) |
| `String.replace` inserted into the search fence's pipeline | 3 failures (call-site check, closed-list check, matching in-memory plant, which no-ops on the edited file) |
| extra `Application.put_env` and `Keyword.new()` call in `boot!` | 1 failure (closed-list check) |
| real harness | 9 tests, 0 failures |

The test file also holds six in-memory plants (API key, extra option, replaced call, extra environment variable, changed repo, changeset), all caught.

Lanes on the committed test:

| Command | Result |
|---|---|
| `mix format --check-formatted` | clean |
| `mix test test/release/guide_harness_contract_test.exs` | 9 tests, 0 failures |
| `mix test test/release` | 197 tests, 0 failures, 3 excluded |
| `mix verify.core --exclude integration --exclude docs_contract` | 6 properties, 1522 tests, 1 failure, run twice with the same result. The failure is `NoHumanGatesContractTest` "active verification and UAT artifacts carry no unresolved human-test debt": `199-VERIFICATION.md` still has `status: human_needed`, which is the item this test retires. Changing that status is not part of this change |

Not run: the live test itself and `p199h-meili` (the new test needs no server).
