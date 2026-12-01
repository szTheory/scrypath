# Phase 199 reproduction record (PATH-01, D-43)

Each plan's first commit holds tests and test support only and fails on the code as it was. This file
records what failed, on which commit, with which command, and which commit turned it green. A commit never
records its own SHA: a row's SHA is written after the commit exists and lands with the next commit. No
recorded SHA is rebased, amended or force-pushed afterwards.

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
