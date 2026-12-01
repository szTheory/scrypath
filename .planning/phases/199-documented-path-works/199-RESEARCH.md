# Phase 199: Documented path works - Research

**Researched:** 2026-11-30, against HEAD `d69b32dc` on `gsd/phase-199-documented-path-works`
**Domain:** Elixir library (Meilisearch settings, index management, operator reads, Oban), guides, release train
**Confidence:** HIGH for code anchors and release-please behavior (source read); MEDIUM for the D-39 design (the
server primitive was probed, the design is not implemented) and for sizing

<user_constraints>
## User Constraints (from CONTEXT.md)

### Locked Decisions

### Maintainer approvals (2026-11-30)

These satisfy FLOW-02 and any one-way checkpoint. Do not ask for them again. A Hex release still needs
its own explicit yes.

- **D-01:** Add operator result fields and three error reasons, and retire `{:task_history_truncated, _}`.
  Fields: `truncated?`, `truncated_lists` on `status.backend` and the queue section,
  `not_observed_reason` on the queue section, and `backend:` and `queue:` maps on
  `%FailedSyncWorkInspection{}`. Errors: `{:oban_queue_not_observed, reason}`,
  `{:oban_queue_read_failed, info}`, `{:task_history_not_visible, %{index_uid: uid}}`.
  — **Reversibility:** one-way — published return and error shapes.
- **D-02:** In `:oban` mode, when the queue was not read, the plain `failed_sync_work/2` call **always**
  returns `{:error, {:oban_queue_not_observed, reason}}`, even if Meilisearch has failed tasks. With
  `reason_class_counts: true` it returns ok, with the Meilisearch rows and a `queue:` map saying the queue
  was not read. Every in-repo caller that must keep showing Meilisearch rows (the `failed` and `retry`
  Mix tasks, ScrypathOps screens) uses the detailed call. `:inline` and `:manual` modes are unaffected.
  — **Reversibility:** one-way — changes what a published call returns.
- **D-03:** Add public `Scrypath.apply_settings/2`.
  — **Reversibility:** one-way — new published function.
- **D-04:** Managed reindex may delete a leftover `<live>__reindex` at the **start** of the next run, only
  when it is no newer than the live index.
  — **Reversibility:** one-way — a deleted index (the rollback copy) cannot be recovered.
- **D-05:** Add two unlisted fixes: every upsert sends the schema's `document_id` as primary key, and a
  first managed reindex with no live index creates the live index first.
  — **Reversibility:** costly — an index keyed on another field starts rejecting writes and must be rebuilt.
- **D-06:** Release point 1 is expected to be **0.4.0**, not 0.3.22 (first new public API, per the adopted
  v1.50 synthesis; the maintainer saw this consequence when approving D-03). Release point 2 is expected
  to be 0.4.1.

**Criterion 5 reading.** "Flag the history as partial" is met by `sync_status/2`, `reconcile_sync/2`
(through its status), the detailed failed-work result and Mix output. The plain list carries no flag.
Each status is read in its own window, so an empty plain list still means a complete failed window.

### Settings step and guides (plan 199-01)

- **D-07:** `Scrypath.apply_settings(schema_module, opts \\ [])` [A-01]: resolves config like sync and
  search (app `:scrypath, :defaults`, call options win); live index only; no new options. `GET` the index;
  on 404 create it with the schema's `document_id` as primary key and wait (never "create and ignore
  `index_already_exists`", which leaves a failed task on every deploy). Send the same resolved settings
  reindex sends and wait; default wait 60,000 ms when neither caller nor app set `inline_timeout`.
  Returns `{:ok, %{index: name, settings: map, task: %{uid: id, status: :succeeded}}}`; errors pass
  through (`:task_failed`, `:timeout`, `:http_error`, `:transport_error`). Safe to re-run, needs no repo,
  re-syncs no documents, no Mix task. `Scrypath.Meilisearch.apply_settings/3` is unchanged.
- **D-08:** The guide's release instruction must be proven, not assumed: a release `eval` starts no
  applications. Test the documented command shape in a `--no-start` run (config loaded, only what
  Scrypath needs started). Do not tell adopters to boot the whole app and its queue consumers.
- **D-09:** Config fence (golden path and README, byte-identical) adds
  `meilisearch_api_key: System.get_env("SCRYPATH_MEILISEARCH_API_KEY"),` [A-03]. Say a server with a master
  key rejects keyless requests; use a scoped key with `search`, `documents.add`, `documents.delete`,
  `indexes.create`, `indexes.get`, `settings.update`, `settings.get`, `tasks.get`. Verify that list with a
  live scoped key. Operator docs add what reindex and promotion need (`indexes.delete`, swap).
- **D-10:** Schema fence, identical in all three guides and README [A-04]:
  `fields: [:title, :body, :status, :inserted_at]`, `filterable: [:status]`, `sortable: [:inserted_at]`,
  `settings: %{searchable_attributes: ["title", "body"]}`; `field :status, :string` everywhere; no
  `sortable_attributes` under `settings:`. Explain that `fields:` is what is sent, so filtered and sorted
  attributes must be in it, and that `search_document/1` users return those keys themselves.
- **D-11:** Context fence defines `update_post/2` itself with `Ecto.Changeset.cast` [A-05], so no
  `Post.changeset/2` is needed.
- **D-12:** Golden path order [A-06]: Dependencies, Meilisearch, config, schema (state the assumed `posts`
  table), context, **Apply index settings**, **Publish a post and search** (one search block, **page 1**),
  next steps. Settings copy: "Meilisearch rejects a filter or sort on an attribute until the index
  settings list it. Syncing a record sends the document only; it does not change settings. Run this step
  before your first search, and again after you change `filterable:`, `sortable:`, `faceting:` or
  `settings:`." Then `{:ok, _} = Scrypath.apply_settings(MyApp.Blog.Post)` for IEx, seeds and releases.
  Keep A-06's note that new `fields:` need records re-synced (and that backfill needs explicit options),
  and its error table (`invalid_search_filter`/`invalid_search_sort`; filter returns nothing; sort has no
  effect; 401/403).
- **D-13:** Sibling guides [A-07, A-08]: repeat only the schema and context fences, byte-identical, and
  link to `golden-path.md#apply-index-settings`. In the walkthrough it is a `###` under section 2
  (headings 1 to 4 are pinned). Web examples add `sort: [desc: :inserted_at]`, drop `preload: [:author]`
  (it raises), and handle a missing `q`. README gets the same schema and config plus one linking
  sentence, within its word and fence-line caps.
- **D-14:** No compile warning or runtime error for filterable or sortable fields outside `fields:`
  [A-10]. Fix the one real instance on the path: add `:inserted_at` to the Phoenix example's `Post`.

### `sortable:` and settings comparison (plan 199-01)

- **D-15:** Union, in a private merge in `Settings.resolve/2` beside the filterable one [B-01, B-02, B-03]:
  after today's schema and runtime merge, explicit `sortable_attributes` entries stay unchanged and each
  declared name not present is appended. All key spellings merge; `[]`/`nil` still get declared names;
  `["*"]` is kept; an empty `sortable:` changes nothing (a hand-set server value survives). "Explicit
  value is kept" means every explicit entry is in the payload.
  — **Reversibility:** costly — changes live index settings at the next apply.
- **D-16:** `compute_drift/2` normalizes atoms to strings on **both** sides, recursively (not a Jason
  round trip) [B-04]. Set comparison only for `sortableAttributes`, `stopWords`, `separatorTokens`,
  `nonSeparatorTokens`, `dictionary`. Everything else stays exact and ordered. This fixes atom
  `ranking_rules` always failing managed reindex, so it lands before any managed-reindex test.
- **D-17:** Contract drift compares declared sortable **and** filterable from the resolved wire [B-05].
  Delete the fixtures' `sortableAttributes` workaround [B-08]. Update the drift guide text and the
  `sortable:` option doc [B-11].

### Reading the Oban queue (plan 199-02)

- **D-18:** Internal read in `lib/scrypath/oban/inspect.ex` [C-01, C-02]. `:oban` mode only; precedence:
  non-nil `oban_inspector` (behaves as today), then an `oban_jobs` list, then the default reader.
- **D-19:** Instance from `Oban.config(Config.oban_module(config))`, rescuing the no-instance errors;
  prefix and dynamic repo through `Oban.Repo`; **no fallback** to a guessed repo, name or prefix [C-03].
- **D-20:** Read only when `conf.engine` is `Oban.Engines.Basic` or `Oban.Engines.Lite`; anything else
  (Dolphin and Pro included, unverified) is not observed. Check `conf.engine`, not
  `Oban.Config.get_engine/1`.
- **D-21:** Filter in SQL, portably [C-05]: the three Scrypath workers; `args["schema"]`; related-worker
  jobs by owner schema, other workers also by current `args["index"]`; no queue filter.
- **D-22:** One query per state (`scheduled, available, executing, retryable, cancelled, discarded,
  completed`), dedupe by id, later wins; never query `suspended`; newest 500 by id (fetch 501);
  `completed` limit 1 within the newest 100,000 ids [C-06, C-07]. **2 s per query and 5 s in total**,
  then `{:oban_queue_read_failed, %{code: :timeout}}`. `truncated_lists` is a subset of
  `[:pending, :retrying, :failed]`.
- **D-23:** Not observed (reason) versus error [C-09]: `:sync_mode`, `:oban_not_available`,
  `:no_running_instance`, `:unsupported_engine` give `observed?: false`; repo down, missing table,
  permission or any raise gives `{:error, {:oban_queue_read_failed, %{exception: _, code: _}}}`; testing
  modes count as observed. `sync_status/2` and `reconcile_sync/2` stay ok when not observed. The plain
  failed list follows **D-02**.
- **D-24:** Return only safe args keys and the first line of the last error; no URL, document snapshot or
  stack frames; no exception message in error terms; no new telemetry [C-10].
- **D-25:** Mix output [C-11]: `Queue observed: no (<reason>)` with `unknown` counts; cut counts `500+`;
  `failed --json` gains a `queue` object; `retry` can say the queue was not observed; a readable
  read-failed message.
- **D-26:** Tests [C-14]: a real Lite instance with no inspector (a fake `oban:` module plus an inspector
  bypasses the reader and proves nothing); a Postgres file added to `@postgres_tests`;
  `mix verify.no_optional_deps`. Docs [C-15]: claim only "no failed jobs found in `oban_jobs` at read
  time"; `Oban.Pruner` defaults to 60 s; Mix tasks start the app including queue consumers.

### Long task history (plan 199-02)

- **D-27:** One shared read for status and failed work: four windows in this order, `enqueued,processing`,
  `failed`, `canceled`, `succeeded`, newest N each, dedupe by uid with the later window winning; keep only
  statuses that belong to the window; any HTTP or payload error fails the call [Dn-01]. The order is part of
  the contract and is pinned by a test [Dn-02]. `failed` and `canceled` stay separate: combined, a bulk
  cancel returns a false empty (seen live) [Dn-03].
- **D-28:** Stop requesting `indexSwap` (it silently ends pagination) [Dn-04]. `task_history_limit` means
  newest N **per status**, default 1,000 [Dn-05].
- **D-29:** `status.backend.truncated?` = any window cut; `truncated_lists` ⊂ `[:pending, :failed]`. Invariant:
  an empty list not named there is a complete answer [Dn-06]. Detailed failed-work result carries the same
  [Dn-07]. No new reconcile field; reindex visibility reads limit 1 per window [Dn-08].
- **D-30:** A first page with no results and `total > 0` returns `{:task_history_not_visible, _}` (a key
  scoped elsewhere otherwise reads as clear); skip when `total` is absent [Dn-09].
- **D-31:** Mix wording per [Dn-10] (always print `Backend history: complete|partial`, `1000+`, additive
  JSON). Partial is normal on a busy index: no screen shows it as a warning.
- **D-32:** Fixtures and ScrypathOps change in the same PR [Dn-13]: the fake client honors `statuses`; the
  history stress scenario expects ok and partial; add an unreadable-backend scenario; delete the
  unreachable truncation clause. Tests per [Dn-14], including live 1 failure plus 1,200 additions in
  `live_operator_verification_test.exs` and the scoped-key case. Docs per [Dn-12].

### ScrypathOps changes (minimum)

- **D-33:** Fix only what would become false: `search_health.ex` must not say "Queue not used" for an unread
  queue; the control room must not say no failed sync jobs were found when Oban jobs were not read; every
  screen handles the new errors without crashing; the promotion reason and copy from D-34. Follow the
  copy rules and glossary; say "screen", never "surface". Run `mix verify.ops_ui`, and
  `mix verify.ecommerce_mounted` once on the final head. These are wording and state fixes on existing
  screens, noted for the milestone-end review.

### Leads, reindex, promotion and ids

- **D-34:** Lead 2, fix (199-03) [E-03]: reconcile reads both indexes (new internal get-index call). Target
  `createdAt` not later than live's → `cutover: :completed`, and promotion is blocked
  (`:prepared_index_not_newer`). Target missing, read error or no timestamp → `observed?: false`
  (fail closed). Screen: "prepare a new index first; this one is not newer than the live index" and "This
  index holds the previous data. Promoting it would put that data back."; help adds "Promote only after your
  reindex call has returned." **D-28 must not ship without this**: today's history error blocks promotion by
  accident.
- **D-35:** New finding, fix with D-34: the reindex `task_state` counts only tasks enqueued at or after the
  `createdAt` of the index that now holds the name. Task history survives deletion and moves with swaps, so a
  clean reindex can read `:failed` forever.
- **D-36:** Lead 5, fix (199-03) [E-06]: no repair action while a reindex is pending; `:completed` falls
  through to the failed-work or backfill branch; `:reindex` is never offered. Fix the operator guide example.
- **D-37:** Lead 3, fix (199-02, ships with the queue reader) [E-04]: among rows with the same id take the
  single retryable one; none retryable → first match; two → raise naming the sources. No `--source` switch.
- **D-38:** Lead 4, fix (199-01) [E-05]: the settings diff message names `Scrypath.apply_settings/2` and
  `guides/drift-recovery.md`; a test asserts every `mix scrypath.*` named in `lib/`, `guides/` and `docs/`
  exists.
- **D-39:** Lead 1, per D-04 (199-03): at the start of a run, if the target exists and is no newer than
  live (D-34's rule), delete it, wait, then continue; a newer one (running or failed build) is refused as
  today; unreadable or missing timestamps refuse. Evaluate against the live index **as it was before this
  run created anything**: if live was absent, delete nothing. Update `guides/drift-recovery.md` ("call
  `reindex/2` again") to say when a rerun works and when to delete the leftover by hand.
  **Planner must close:** today the failing create is the only guard against two concurrent rebuilds, and a
  check-then-delete on a stale read could delete the other run's new index (reasoned from code, never run).
  Write the failing test with a fake client and close it without weakening the guard; if closing it needs a
  new public option or error shape, stop and ask.
- **D-40:** Primary key (199-03) [E-07]: send `?primaryKey=<document_id>` on every upsert, backfill
  included. Live tests: a tenant schema syncs on a fresh index; a `:slug` schema keeps two records.
- **D-41:** First reindex (199-03) [E-08a]: with `cutover?: true` and no live index, create an empty live
  index with the same key and wait **before** creating the target; searches return empty during that build.
- **D-42:** "Small" for any further finding means all of [E-01]: at most 50 non-test lines in 4 files, no
  public contract change, one obvious behavior, no new delete, swap or overwrite, a deterministic
  failing-first test, fits the cap. An unlisted defect also needs a scope yes. Everything else goes in
  `199-FINDINGS.md` [E-10].

### Proof, slicing and release

- **D-43:** Red first [F-01, F-02, F-03]: each plan's first commit is test-only and fails on current code;
  record SHAs, command and trimmed output in `199-REPRO.md`; no rebase or force-push afterwards (the PR ref
  keeps the commits through the squash). A non-reproducing defect is dropped with its passing output. Never a
  skipped, excluded or "known failure" test on `main`.
- **D-44:** Test placement per [F-04]. Add one core guard that every `:integration` or `:postgres` test file is
  in a curated list or an allowlist with a reason [F-05].
- **D-45:** Guide proof [F-06, A-09]: one helper `test/support/guides.ex` (`fence!/2` requiring exactly one
  match, `compile!/2`), reused by Phase 201. Run the **golden path** live from its own fences; allowed harness
  is a closed list (rename `MyApp`, define the repo and `posts` table, set env vars, add an index prefix),
  never injecting a key, URL or function. Assert **ordered ids** with equal-relevance seeds whose expected
  order differs from id order, plus one unpublished row. Planted failures first assert the source changed:
  settings step removed (400 `invalid_search_filter`), `:status` out of `fields` (zero hits),
  `:inserted_at` out of `fields` (wrong order, no error). Siblings get an offline contract: identical
  fences, zero compile diagnostics, filterable and sortable within `fields`, the link.
- **D-46:** **Three plans** [F-08]: `199-01` documented path (D-07 to D-17, D-38, guide proof, list guard);
  `199-02` operator truth (D-18 to D-33, D-37); `199-03` reindex, promotion and close (D-34 to D-36,
  D-39 to D-42, findings, release notes, the PR), after 02 because it shares `reconcile.ex`. D-01 and D-02
  land with 199-02. **No new git worktrees** (maintainer, 2026-11-30): run the plans one at a time in the main
  checkout on `gsd/phase-199-documented-path-works`. **One PR, one release.** Cut nothing approved above
  without asking.
- **D-47:** PR title `fix: make the documented search path work and report sync state truthfully`; the body
  ends with a `BEGIN_COMMIT_OVERRIDE` block, one adopter-worded line per shipped fix plus a `feat:` line for
  `apply_settings/2`; no `!` or `BREAKING CHANGE` [F-09]. Getting 0.4.0 needs `Release-As: 0.4.0` (the config
  bumps features as patches). **Planner must verify** how that footer interacts with the override block, and
  update the install lines to `~> 0.4` in the release PR (`docs/releasing.md`; the install-line guard goes
  red by design). Guides on `main` keep `~> 0.3` until then and say "0.4.0 or later" in prose [F-11].
- **D-48:** Upgrade notes in two places [F-10, B-10]: an "Upgrading from 0.3.21 or earlier" section in the
  owning guide, in the PR; and a human commit adding `### Upgrade notes` to the release PR's CHANGELOG after
  the last other merge. No `[Unreleased]` section.
- **D-49:** Local lanes before push, cheapest first, on the committed head [F-12]; record each skip. Live runs
  use a task-scoped, production-mode keyed Meilisearch, cleaned up afterwards. Record the keyed `docker run`
  mirror in `.planning/reference/CI-EFFICIENCY.md`.
- **D-50:** Release point 1 [F-14] with 0.4.0: stop and ask; after the yes, release verification, then a keyed
  `Mix.install` smoke running the golden path **read from the installed package**, and a HexDocs check.
  Phase directory contents per [F-15]; no UAT.

### Behavior changes the upgrade notes must state

Declared `sortable:` fields are sent at the next apply or reindex, and hand-set sortable attributes are
removed on schemas that declare `sortable:`; `settings.diff` reports drift until then. `:oban` status and
failed work now read `oban_jobs`, may show new failures, may say "not observed", and the plain failed list
errors when the queue cannot be read. `task_history_limit` is per status and the old truncation error is
gone. An index keyed on another field than `document_id` rejects writes. Reindex deletes an older leftover
prepared index. The screen no longer allows promoting old data back. Keys need `indexes.get` (and
`indexes.delete` for reindex).

### Overruled in the notes (do not follow)

- `[A-02]` app-module workaround: superseded by D-03. `[A-06]` wording keeps its text but calls the function.
- `[B-06]` settings passthrough and `[B-10]`'s last bullet: out of this phase.
- `[C-04]` Dolphin allowed; `[C-06]` 5 s per query; `[C-09]` "error only when empty"; `[C-12]` retry copy;
  `[C-13]` beyond D-33.
- `[Dn-11]` forwarding `--task-history-limit` in `retry`: findings note.
- `[E-02]` hand over, delete after swap, "never delete at start": superseded by D-04 and D-39.
- `[F-07]` run all three guides live; `[F-13]` key the root `compose.yaml`; `[F-09]`/`[F-14]` version 0.3.22.
- `[F-01]` merging executor worktrees and `[F-08]` parallel worktrees: no new worktrees (D-46).
- `[G]` Q-list is answered above.

### Claude's Discretion

Internal function names, module layout, test file names, exact Mix phrasing beyond the quoted strings, and
task breakdown inside the three plans.

### Deferred Ideas (OUT OF SCOPE)

Record each in `199-FINDINGS.md` with its evidence.

- **Open data hazard:** promoting during a running reindex puts old data live while `reindex/2` returns
  success. D-34 does not block it. The full fix needs a build-complete marker (design).
- `reindex/2` and `backfill/2` ignore `config :scrypath, :defaults` (a fix must drop `sync_mode: :oban`
  from defaults for reindex).
- Unrecognized schema `settings:` keys (for example `pagination`, `embedders`) are dropped by default, so the
  pagination passthrough claimed in prep notes is false. No guide may claim it; affects Phase 201.
- Typo tolerance: partial maps and unsorted `disable_on_words` fail verification; keyword form crashes apply;
  string-keyed synonyms rejected; faceting value settings never sent; partial granular filterables and
  duplicate searchable or displayed entries drift.
- Retry prints success when Oban inserts nothing; retrying a delete removes ids even if rows exist again;
  `scrypath.retry` drops `--task-history-limit`.
- `guides/meilisearch-concepts.md` does not compile; `guides/multitenancy.md` filters an unprojected field
  (Phase 201 doc fixes).
- ScrypathOps screens show a cut list's count without `+` (needs over 1,000 failed or pending tasks).
- Compile warning for filterable or sortable fields outside `fields:` (revisit if the walk hits it).
- F3 swap tasks invisible; F2 error-text bounds; D2 receipts (already outside the phases).

### Reviewed Todos (not folded)
- "Trim the README": matched on keywords only; its scope is separate. D-13 touches the README only for the
  schema, config and one link.
</user_constraints>

<phase_requirements>
## Phase Requirements

| ID | Description (short; full text in `.planning/REQUIREMENTS.md`) | Plan | Research support |
|----|--------------------------------------------------------------|------|------------------|
| PATH-01 | Each defect reproduced by a failing test first; else dropped with evidence | all | Validation Architecture, "Red-first order" |
| PATH-02 | Golden path and sibling guides work as written against keyed Meilisearch | 199-01 | Anchors 199-01; note A |
| PATH-03 | `sortable:` reaches the server; set comparison; upgrade note | 199-01 | Anchors 199-01; note B |
| PATH-04 | Oban mode reads the queue or says it did not | 199-02 | Anchors 199-02; note C; pitfalls 6 to 8 |
| PATH-05 | Works past 1,000 tasks and says when history is partial | 199-02 | Anchors 199-02; note D; pitfall 9 |
| PATH-06 | Five leads checked, fixed or handed over | 199-01 (L4), 199-02 (L3), 199-03 (L1, L2, L5) | Anchors; note E |
| PATH-07 | Every upsert sends `document_id` as primary key | 199-03 | Code example 3 |
| PATH-08 | Reindex works fresh and twice; deletes only a leftover no newer than live | 199-03 | "D-39: closing the check-then-delete race" |
| FLOW-01 | No Hex release or release-PR merge without an explicit yes | 199-03 close | "D-47" |
| FLOW-02 | No new public API or dependency without asking; at most 5 plans | all | Sizing; Open Question 1 |
| FLOW-03 | Never stage the three config files; local mirrors; keyed tests | all | Validation Architecture |
| FLOW-04 | Milestone-end review after the last phase | not in 199 | Record only |
</phase_requirements>

## Summary

Four findings change the plans.

1. **D-39 can be closed without a new public option or error shape, but not for free.** I know of no conditional
   delete in Meilisearch 1.15 [ASSUMED, A2]. The atomic primitive used here is "creating an index that already exists
   fails" [VERIFIED: probe]. The recommended design claims a leftover through a short-lived, empty, Scrypath-owned index named after that
   leftover, then re-reads the leftover before deleting it. The cost is a third index name on the adopter's server,
   which a key limited to exact index names cannot create; for such a key the run refuses exactly as today.
2. **`Release-As: 0.4.0` must sit inside the `BEGIN_COMMIT_OVERRIDE` block.** In release-please 17.6.0 (bundled by
   the pinned action v5.0.0) the override replaces the whole commit message, so a footer anywhere else is ignored
   and the config would produce 0.3.22. The release PR also has two test files pinning `~> 0.3` that
   `docs/releasing.md` does not list.
3. **The notes missed or understated several change points:** a second "Queue not used" source in ScrypathOps
   (`posture.ex` retained evidence), a restriction D-39 needs (delete only the default `<live>__reindex` name),
   fake index-management modules that will break (including one in `test/support`), a get-index client call that
   plan 199-01 needs before 199-03, and a pinned claim in `ARCHITECTURE.md`.
4. **Three plans hold the scope but not three executor contexts.** 199-02 touches the library, Mix tasks, fixtures,
   ScrypathOps and guides and should be expected to need a fresh executor partway.

**Primary recommendation:** plan 199-01, 199-02, 199-03 sequentially as locked, with one commit per task as a
resume point; build the D-39 claim design with its guard tests, and tell the maintainer in one plain paragraph that
it adds a temporary claim index.

## Architectural Responsibility Map

| Capability | Primary tier | Secondary tier | Rationale |
|------------|-------------|----------------|-----------|
| `Scrypath.apply_settings/2`, upsert primary key | Library (backend) | Meilisearch server | Scrypath resolves config and drives server tasks |
| Settings resolve and drift comparison | Library | Mix tasks, ScrypathOps (readers) | One resolver feeds apply, reindex and drift |
| Oban queue read | Library | Host database via `Oban.Repo` | Prefix, dynamic repo and engine come from the host's Oban config |
| Task history windows and truncation flags | Library | Meilisearch server | Server owns paging; library owns honesty about it |
| Reindex ownership and leftover cleanup | Library | Meilisearch task queue | The task queue is the only serialization point shared by separate nodes |
| Promotion eligibility and copy | ScrypathOps screens (LiveView) | Library reconcile report | Screens decide what may be offered from library facts |
| Guides | Shipped docs (HexDocs) | Test lanes | Executable contract tests keep them true |
| Release version | GitHub Actions (release-please) | PR body | The merged PR body is the release input |

## Project Constraints (from AGENTS.md)

No `CLAUDE.md` exists; no `.claude/skills/` or `.agents/skills/` directory exists in the repo.

- Call a UI screen a "screen", never "surface", in UI, storybook, glossary and new notes.
- Never write the maintainer's account name or an absolute home path into committed files, commit messages or PR text.
- No new git worktrees; work in the main checkout on the phase branch.
- No new runtime dependency without asking; prefer a small copy over a dependency.
- Pre-push confidence: run each required lane's local mirror on the committed head; record each skip with its reason.
- Squash-merge a green PR without asking; Hex releases and release-please PRs need the maintainer's explicit yes.
- No human UAT; verification is automated. Never weaken what a check proves to get green.
- Docker: task-scoped names, clean up, check `docker system df`; never stop another project's containers.
- Update `.planning/PROJECT.md` when shipped claims change (`apply_settings/2` is one). Record CI timing findings in
  `.planning/reference/CI-EFFICIENCY.md`.
- ScrypathOps changes follow the copy rules and glossary; AGENTS.md "UI work" applies. CONTEXT D-33 scopes this
  phase's screen edits to wording and state fixes noted for the milestone-end review.
- An unfinished `PLAN.md` must not contain any of the three human-gate marker strings listed at
  `test/scrypath/no_human_gates_contract_test.exs:4-8` (not repeated here, so this text is safe to copy into a
  plan); the `core` lane fails otherwise. The release stop is written as a decision.

## Standard Stack

No new library. Versions are the locked ones [CITED: `mix.lock:11,30,34`, read by search: `"ecto" ... "3.14.3"`,
`"oban" ... "2.24.2"`, `"req" ... "0.7.5"`].

| Library | Locked | Role in this phase |
|---------|--------|--------------------|
| req | 0.7.5 | `params:` on upsert; `get_index`, `delete_index` |
| ecto | 3.14.3 | queue query, guide harness |
| oban (optional, `~> 2.21`) | 2.24.2 | `Oban.config/1`, `Oban.Job`, `Oban.Repo` |
| ecto_sqlite3, postgrex (test only) | per lock | Lite and Basic engine proofs, guide harness |
| Meilisearch image | `getmeili/meilisearch:v1.15` (probe reported 1.15.2) | live proofs, keyed |

## Package Legitimacy Audit

This phase installs no package. `mix.exs` and every lock file should be unchanged by the phase diff.
**Packages removed as [SLOP]:** none. **Flagged [SUS]:** none.

## Architecture Patterns

### System Architecture Diagram

```
adopter code / release eval ──> Scrypath.apply_settings/2 ──> GET live index ──404──> create (document_id) ──wait
                                                     └──────────> PATCH settings (resolved, incl. sortable) ──wait

reindex/2:
  read live (before creating anything) ──┬─ absent & cutover? ──> create empty live ──wait
                                         └─ present & target is "<live>__reindex" & target not newer
                                              └─> claim (create claim index) ──fail──> skip (no delete)
                                                    └─> re-read target == claimed one ──no──> release, skip
                                                          └─> delete target ──wait──> release claim
  create target (unchanged guard: fails if it exists) ──> settings ──> verify ──> backfill ──> swap

status / failed work / reconcile:
  4 task windows (pending, failed, canceled, succeeded) ──> flags
  oban mode ──> inspector | oban_jobs | default reader (running instance -> Oban.Repo) ──> observed | not observed | error
  reconcile target history ──> GET target + GET live ──> task_state since target createdAt; cutover by age
        └─> ScrypathOps PromotionEligibility ──> promote offered or blocked
```

### D-39: closing the check-then-delete race

**Why a plain check-then-delete is unsafe.** Runs A and B both read the old leftover. A deletes it and creates its
build under the same name. B, still holding the old read, deletes A's build; A's next document write recreates the
index and A can cut over a partial one. Today's only guard is the failing create
[VERIFIED: lib/scrypath/reindex.ex:40-42, quoted:
`with {:ok, create_result} <-` / `meilisearch.create_index(schema_module, document_id, workflow_config),` /
`{:ok, _create_result} <- maybe_wait_for_result_task(create_result, workflow_config),`].

**What the server offers** [VERIFIED: probe 2026-11-30 against a keyed, production-mode
`getmeili/meilisearch:v1.15` (1.15.2), container removed afterwards]:

| Probe | Observed |
|-------|----------|
| Two concurrent creates of one uid | one task `succeeded`, one `failed` with `index_already_exists` |
| Delete of a missing uid | HTTP 202, task `failed` with `index_not_found` |
| `GET /indexes/{uid}` | `createdAt`, `updatedAt`, `primaryKey`; `createdAt` has nanoseconds and changes on delete plus recreate |
| Creation task timing | `enqueuedAt` `...16.378285465Z`, index `createdAt` `...16.383959381Z` (enqueued before the index exists) |
| Key limited to `["x_post","x_post__reindex"]` creating `x_post__reindex__claim_1` | HTTP 403 `invalid_api_key` |
| Key limited to `["x_post*"]`, same create | HTTP 202 |

No delete request takes a precondition, so no design that touches only the two existing names can make the delete
conditional [ASSUMED: reasoned from the API calls Scrypath has and the probe; the full Meilisearch API was not
audited for a conditional delete].

**Recommended design (no new public option, no new error shape).** Delete only when every step holds; any other
outcome falls through to the unchanged target create, which refuses with today's
`{:error, {:task_failed, task}}` / `index_already_exists`.

1. `target == "#{live}__reindex"`. D-04 approved deleting that name only. Without this check, a caller's
   `target_index:` naming an older index, or the live index itself (equal age counts as "not newer"), would be
   deleted. The default is [VERIFIED: lib/scrypath/reindex.ex:29, quoted:
   `target_index = Keyword.get(config, :target_index) || "#{live_index}__reindex"`].
2. Read **live first**, then target, before creating anything. Live absent or unreadable: delete nothing.
   (Reading live first is the conservative order: live's age only moves forward at a cutover.)
3. Target readable, both `createdAt` parse, target not newer than live.
4. Claim: create `"#{target}__claim_#{unix_microseconds_of_target_createdAt}"` through the existing
   `meilisearch.create_index/3` with `target_index:` set to the claim name, and wait. Only one caller can win.
5. Re-read the target **under the claim** and require the same raw `createdAt`.
6. Delete the target and wait for `succeeded`; then delete the claim and wait (log a failure, never fail the run).

Claim release rules: delete task `succeeded` or `index_not_found`: release. Delete task failed otherwise: release,
return the error. Delete wait timed out or transport error (outcome unknown): **keep** the claim and return the
error; releasing it would let another run queue a second delete behind a third run's create.

Why this closes the race: every automatic delete of one leftover goes through that leftover's claim; the holder
re-reads under the claim; the claim is released only after the delete finished, so a late claimant re-reads a
different index or none. A run that finds the claim taken may still win the target create in the gap after the
delete; that is the unchanged guard picking one owner, and nothing of anyone's is deleted.

**Consequences the plan must carry (plain words).**

- A new, empty index appears briefly during cleanup. Keys must cover the claim name with a trailing-wildcard
  pattern (`<live>*` was the probed form) and have `indexes.create`, `indexes.get`, `indexes.delete`. A key listing
  exact names keeps today's behavior: the rerun refuses and the leftover is deleted by hand. Criterion 7's second
  reindex therefore needs such a key (the CI master key qualifies).
- A crash, timeout or missing `indexes.delete` between claim and delete leaves a claim behind; that leftover is then
  never auto-deleted. Recovery is today's: delete `<live>__reindex` by hand (the claim index can be deleted too).
- A manual raw swap (`Scrypath.Meilisearch.swap_indexes/2`) between re-read and delete is outside the guarantee.
- A refused concurrent run still adds a failed `indexCreation` task to the target's history, as today; after D-35 it
  counts against the build that is running. Record in findings.
- Findings entry, narrow edge inside the approved rule: on a fresh install, `cutover?: false` builds the target
  first; if an app write then creates the live index, the target looks "not newer" and the next run may delete it,
  even while it is still building. D-41 does not create live for `cutover?: false`.
- A leftover from a failed first build on 0.3.21 or earlier (no live index): the first rerun creates live and still
  refuses (live was absent, so nothing is deleted); the next one cleans up. Say so in `guides/drift-recovery.md`.

**Rejected** (each narrows the window or needs approval): re-read immediately before delete (still two requests);
delete and trust "second delete fails" (a create can land between them); cancel the delete task (races its
execution); age threshold (unrelated to ownership); `:global` lock (misses unclustered nodes such as a release
`eval`); database advisory lock (adapter-specific, new failure mode); remembering the target's `createdAt` and
refusing the swap (detects but does not prevent the delete, and needs a new error, so it is the CONTEXT stop).

**CONTEXT stop condition:** not triggered by this design, which adds no public option and no error shape
[ASSUMED reading, see Open Question 1]. If the claim index is refused, there is no other closure that avoids a new
error shape, and the planner must stop and ask.

**Deterministic tests** (core lane, `test/scrypath/reindex_test.exs` or a sibling file). Use the real
`Scrypath.Meilisearch` module with a stateful fake `meilisearch_client:` (an Agent holding `uid => createdAt` and a
task table; apply each task at enqueue so order is FIFO; `task/2` returns the terminal status) and a fake
`backfill:`. Reindex rejects unknown options, so pass hooks through the process dictionary.

```elixir
# Sketch. Fake client functions needed: create_index/3, get_index/2, delete_index/2,
# update_settings/3, get_settings/2 (or skip_settings_verification?: true), swap_indexes/2, task/2.
def get_index(uid, _config) do
  answer = Server.get(uid)
  if hook = Process.delete({:after_get, uid}), do: hook.()   # fires after the answer is fixed
  answer
end

test "a run holding an old read never deletes the index another run built meanwhile" do
  Server.put(live, created: 2)
  Server.put(target, created: 1)

  Process.put({:after_get, target}, fn ->   # "run A" finishes delete + create here
    Server.drop(target)
    Server.put(target, created: 3)
  end)

  assert {:error, {:task_failed, task}} = reindex()
  assert task.raw["error"]["code"] == "index_already_exists"
  assert Server.created(target) == 3
  refute target in Server.deleted_after(3)
end
```

Companion cases: claim already held (pre-create it; target untouched, same error); older leftover is deleted, claim
released, run succeeds; newer leftover refused; unreadable or missing `createdAt` refused; explicit older
`target_index:` never deleted; `target_index:` equal to live never deleted; live absent deletes nothing and creates
live before the target (D-41); delete timeout keeps the claim.

**Red-first caveat.** The two race tests **pass on current code**, because today nothing is deleted. They are guard
tests, not reproductions. Order for 199-03: (1) test-only commit (second-reindex and first-reindex tests red, race
tests green); (2) before the claim, run the race tests against the plain check-then-delete version and paste the
failure into `199-REPRO.md`; (3) add claim and re-read; green. Add no product knob to disable the claim.

### D-47: `Release-As: 0.4.0` with `BEGIN_COMMIT_OVERRIDE`

Pin chain [VERIFIED: `.github/workflows/release-please.yml:35`, quoted
`uses: googleapis/release-please-action@45996ed1f6d02564a971a2fa1b5860e934307cf7 # v5.0.0`; that commit's
`package-lock.json` locks `release-please` 17.6.0]. All source quotes below are from the published
`release-please@17.6.0` package, read 2026-11-30.

| Fact | Evidence |
|------|----------|
| The override replaces the **whole** message, taken from the PR body | `build/src/commit.js` `preprocessCommitMessage`: `commit.pullRequest.body.split('BEGIN_COMMIT_OVERRIDE')[1]` ... `.split('END_COMMIT_OVERRIDE')[0].trim()`; `if (overrideMessage) { return overrideMessage; }` else `return commit.message;` |
| So a footer in the squash title, in PR prose, or outside the block is ignored | follows from the row above [VERIFIED: source] |
| A `Release-As` footer inside the block is recorded on the parsed commit | `commit.js`: `const semanticFooter = node.value.toLowerCase() === 'release-as';` ... `headerCommit.notes.push({ title: 'RELEASE AS', text: releaseAs, });` |
| That note forces the version | `build/src/strategies/base.js:330-334`: `conventionalCommits.find(... note.title === 'RELEASE AS')` ... `return version_1.Version.parse(note.text);` |
| Without it a `feat:` line bumps a patch here | `versioning-strategies/default.js`: `else if (features > 0) { if (version.isPreMajor && this.bumpPatchForMinorPreMajor) { return new versioning_strategy_1.PatchVersionUpdate();`; config [VERIFIED: release-please-config.json:4-5, quoted: `"bump-minor-pre-major": true,` `"bump-patch-for-minor-pre-major": true,`]. 0.3.21 becomes 0.3.22 |
| The footer does not become a changelog bullet or breaking note | `changelog-notes/default.js` keeps only `note.title === 'BREAKING CHANGE'` notes |
| Official docs | package `README.md`: "When a commit to the main branch has `Release-As: x.x.x` (case insensitive) in the **commit body**"; "edit the body of the merged pull requests and add a section like: BEGIN_COMMIT_OVERRIDE" and "will not work with plain merges" |

PR body shape (title as D-47):

```
<summary prose that never spells either marker>

BEGIN_COMMIT_OVERRIDE
fix(docs): ...
fix(settings): ...
feat: add Scrypath.apply_settings/2 ...
fix(operator): ...
Release-As: 0.4.0
END_COMMIT_OVERRIDE

<attribution lines, ignored because they are outside the block>
```

- The footer goes **last inside the block**. One line per commit with no blank lines matches the 0.3.18 body, which
  produced seven bullets [VERIFIED: body of commit `b67c964` and CHANGELOG 0.3.18].
- `split(...)[1]` takes the **first** occurrence: mentioning the opening marker anywhere earlier in the body breaks
  the override.
- Every line in the block must be `type(scope): text` or the footer. A parse failure is only logged at debug level
  and the chunk is dropped (`commit.js`, `catch (_err)`). Avoid a space followed by `#` inside lines.
- **No runtime probe was run.** A local parser run was denied by the session's permission classifier and was not
  retried another way. Confirm on the artifact instead: before asking for the release yes, the release PR title,
  `mix.exs`, `.release-please-manifest.json` and the CHANGELOG heading must all read 0.4.0 and the bullet list must
  match the block. Recovery: edit the merged PR body and rerun the Release Please workflow
  (`workflow_dispatch` exists).

**Release-PR commit must edit** (the bot PR goes red otherwise):

| File | Pin |
|------|-----|
| `README.md:45`, `guides/golden-path.md:20` and the "0.3.x" sentence at `:25`, `guides/outside-adopter-intake.md:21`, `guides/support-and-compatibility.md:17`, `website/scripts/build.mjs:139` | listed in `docs/releasing.md` |
| `test/scrypath/docs_contract_test.exs:393-394` and `:489` (package lane) | **not listed**; quoted `assert_contains_all(@readme, [~S\|{:scrypath, "~> 0.3"}\|])` |
| `test/scrypath/phase99_contract_test.exs:156-159` (repository-contracts lane) | **not listed**; quoted `assert_contains_all(@support_guide, [~S\|{:scrypath, "~> 0.3"}\|])` |
| `CHANGELOG.md` `### Upgrade notes` | D-48 |

Update `docs/releasing.md` in the phase PR to name the two test files. Seven Dependabot PRs (#193 to #199) were open
on 2026-11-30; do not merge one between pushing the upgrade notes and the release merge, because a push to `main`
can rebuild the release branch and drop the hand edit [CITED: note F, F-10].

### Code anchors by plan (checked at HEAD)

Line numbers confirmed unless a row says otherwise. Mismatches with CONTEXT or the notes are marked **NEW**.

#### 199-01 documented path

| File and anchor | Change | Pinned by |
|-----------------|--------|-----------|
| `lib/scrypath.ex` near `reindex/2` `:472` | add `apply_settings/2` with doc and spec | new unit test |
| `lib/scrypath/config.ex` `resolve!/1` | **NEW** "neither caller nor app set `inline_timeout`" must look at app defaults, per-repo `:scrypath` config and opts **before** resolve, because resolve fills 5,000 | unit test |
| `lib/scrypath/meilisearch/client.ex` | **NEW ordering** add `get_index/2` here (D-07 reads the index first); 199-03 reuses it | `client_test.exs` or `meilisearch_test.exs` |
| `lib/scrypath/meilisearch.ex`, `meilisearch/index_management.ex` | ensure-index helper; `create_index/3` writes to `target_index:` or the reindex name, so pass the live name explicitly; D-41 reuses it. New functions on the public module are `@doc false` | `meilisearch_test.exs:395` |
| `meilisearch/settings.ex` `resolve/2` `:15`, filterable merge `:37`, `compute_drift/2` `:425` | D-15, D-16 | `settings_test.exs` (stubs echo declared values, note B) |
| `operator/index_contract_drift.ex` `declared_wire` `:42`, `compare_filterable` `:85`, `compare_sortable` `:103` | D-17 | `operator/index_contract_drift_test.exs` |
| `lib/scrypath/options.ex:21` | `sortable:` doc | |
| `lib/mix/tasks/scrypath.settings.diff.ex:124` | D-38; the only dead task name found in `lib/`, `guides/`, `docs/`. Nested tasks live under `lib/mix/tasks/scrypath/`; resolve names with `Mix.Task.get/1` and drop trailing periods | `test/mix/tasks/scrypath_settings_diff_test.exs:104` asserts the old string |
| `fixtures/scrypath_fixtures/lib/scrypath_fixtures/applied_settings.ex:65-72` | delete workaround | `mix verify.ops_ui` |
| `examples/phoenix_meilisearch/lib/scrypath_demo/blog/post.ex` `fields:` | add `:inserted_at` (confirmed missing). It also has `id` and `tenant_id`, the D-40 shape | advisory `phoenix-example` |
| `guides/{golden-path,getting-started,phoenix-walkthrough,phoenix-contexts,relevance-tuning}.md`, `README.md` | D-08 to D-13, D-48 | `docs_contract_test.exs:276-330, 489-570, 635-720, 757, 814`; readme and snippet parity tests |
| `dev/mix/tasks/verify.meilisearch_smoke.ex:24-29` | add the guide live file | D-44 guard |
| `test/support/guides.ex` (new) | **NEW mismatch** `SnippetParity` is `test/support/release/snippet_parity.ex` (`Scrypath.Release.SnippetParity`), not under `test/support/docs/` | |

Guide harness facts: evaluate the config fence with `Config.Reader.eval!/2` and `Application.put_all_env/1`
[VERIFIED: ran on Elixir 1.19.0], restoring the env afterwards. The offline sibling compile needs a stub `Repo`
under the renamed namespace first, or the context fence emits an undefined-module warning. Seed for ordering so the
expected ids match neither ascending nor descending id order (for example fence post id 4 newest, seeds giving
`[4, 1, 2]`, id 3 unpublished). Release command to test and document: `bin/my_app eval
'Application.ensure_all_started(:scrypath); {:ok, _} = Scrypath.apply_settings(MyApp.Blog.Post)'`. `eval` starts no
applications and, from Elixir 1.16, applications are already loaded [CITED: `Mix.Tasks.Release` docs, "One-off
commands"]. A `--no-start` test cannot prove a real release; claim only what it runs.

#### 199-02 operator truth

| File and anchor | Change |
|-----------------|--------|
| `lib/scrypath/oban/inspect.ex:1-15` | whole reader. Today [VERIFIED: :7-12, quoted `{:ok, Keyword.get(config, :oban_jobs, [])}`] |
| `lib/scrypath/oban/enqueue.ex:173-178` | pattern only: it rescues `RuntimeError` alone; D-19 also needs `ArgumentError` |
| `meilisearch/tasks.ex:11-97` | add a new windowed read. **NEW** keep `list_sync_tasks/2` and `list_index_tasks/2` returning `{:ok, [Task]}`: they are also called by `live_operator_verification_test.exs:589-590` and the Phoenix example smoke `:128`. `"indexSwap"` is at `:26`, the truncation error at `:81`, default `1_000` at `:12` |
| `operator/status.ex:17-41, 82-124` | struct defaults and types; `observed?: true` is hard-coded in `summarize_queue/2` |
| `operator/failed_work.ex:132-149`, `retrieval.ex`, `failed_sync_work_inspection.ex` | **NEW** put the D-02 error in `Operator.failed_sync_work/2` (`operator.ex:36-58`), not in `FailedWork.list/3`: reconcile uses `list/3` and must stay ok when the queue is not observed |
| `operator/reconcile.ex:125-153` | four windows, limit 1 |
| `cli/operator_task.ex` `find_failed_work!` `:107`, `render_status` `:132`, `render_failed_work` `:149`, JSON `:173`, reconcile report `:232` | D-25, D-31, D-37 |
| `mix/tasks/scrypath.failed.ex` (plain path), `scrypath.retry.ex` (plain path) | switch to the detailed call |
| `scrypath_ops` `live/sync_drift_live.ex:994` | **NEW** a plain-list caller; D-02 requires the detailed call. `unobserved_queue_copy` `:1622-1629` |
| `components/search_health.ex:451` and `:507` | "Queue not used" and the truncation clause (both confirmed) |
| `scrypath_ops/lib/scrypath_ops/posture.ex:357-364` | **NEW, missed by the notes** retained evidence sets `unused?: true` for any unobserved queue, which renders "Queue not used" at `search_health.ex:492` and `:518`. Use `Posture.queue_unused?/1` (`:272-273`) |
| `live/control_room_live.ex:160` (body) and about `:214` (headline "No sync failures found"), `posture.ex:415` | D-33 wording |
| `live/failed_sync_live.ex:261` | new errors; unobserved with no rows |
| `fixtures/.../fake_meilisearch_client.ex`, `logistify.ex:79-92`, `check.ex`, ops `test/support/copy_surfaces.ex`, stories, `fixtures_round_trip_test.exs` | D-32 |
| `tasks_test.exs:137` (indexSwap), `:141`, `:180` (cap) | rewrite |

#### 199-03 reindex, promotion, close

| File and anchor | Change |
|-----------------|--------|
| `lib/scrypath/reindex.ex:25-70` | D-39, D-41 before the create at `:40` |
| `client.ex` `upsert_documents` `:57-67` | D-40; add `delete_index/2` |
| `operator/reconcile.ex` task state `:174-183`, cutover `:185-196`, actions `:211-244` | D-34 to D-36. When the target is missing set `observed?: false`; keep `:pending` if a pending task exists |
| one shared age predicate (for example in `IndexManagement`) | used by D-34 and D-39 |
| `scrypath_ops/.../promotion_eligibility.ex` | add `:prepared_index_not_newer` before the `failed_work?` branch (`:58`) so moved history does not mask the reason |
| `sync_drift_live.ex` `promotion_reason` `:1460-1476`, `reindex_progress_copy` `:1824-1833` (needs a `:completed` clause); `help_live.ex:164` | D-34 copy |
| Pins of old behavior | `reconcile_test.exs:104`; `operator_tasks_test.exs:323-326`; `promotion_eligibility_test.exs:153,163` |
| Guides | `drift-recovery.md:28` still offers reindex as an action (**NEW**), `:132` "call `Scrypath.reindex/2` again"; `operator-mix-tasks.md:72` `--action reindex`; **NEW** `ARCHITECTURE.md:180` "old-index cleanup as part of the same managed reindex step" is pinned at `docs_contract_test.exs:630`: still literally true, but add that the next run removes an older leftover |

**Fakes that need `get_index` and `delete_index`** (**NEW**, wider than note E):

- `reindex_test.exs`: `RecordingMeilisearch`, `FutureTaskBackend`, `RawTaskBackend`. Return live present and target
  404, or the ordering test sees a D-41 live create first.
- `test/support/loader_backfill_fixtures.ex:176-199` `StubMeilisearch` (SQLite in `core`, Postgres in `backend`).
- Reconcile clients (`get_index` only): `reconcile_test.exs`, `operator_tasks_test.exs`, ops
  `ops_shell_contract_test.exs`, `ops_a11y_contract_test.exs`, `phase173_fixture_source.ex` (ops and ecommerce
  copies), `copy_stubs/{sync_drift,posture,failed_sync,control_room}.ex`, and the fixtures
  `FakeMeilisearchClient`. Only those whose target has task history are reached; check each.

**Demo swap fixture.** `E2ERecovery.prepare_swap` and `prepare_swap_target!` reuse an existing `__reindex`
[VERIFIED: examples/scrypath_ecommerce/lib/scrypath_ecommerce/e2e_recovery.ex:217-218, quoted
`ensure_index_settings!(backend, Product, live_index, config)` /
`ensure_index_settings!(backend, Product, target_index, config)`]. Boot creates live first
(`mix e2e.prepare`), so one fresh focused run should stay promotable [ASSUMED, lane not run]. On a reused stack,
after one promotion the leftover is older and the button is blocked. Make the fixture delete a not-newer target
before ensuring it.

## Don't Hand-Roll

| Problem | Don't build | Use instead |
|---------|-------------|-------------|
| Waiting on server tasks | a new poller | `Tasks.wait_for_task/2` via `maybe_wait_for_result_task` |
| Finding the Oban instance, prefix, dynamic repo | config guessing | `Oban.config/1`, `Oban.Repo` (D-19) |
| Query string on upsert | appending to the path (changes telemetry `path`) | Req `params: [primaryKey: ...]` |
| Reading guide code | a copied snippet | `SnippetParity.fences/1` |
| Config fence evaluation | regex on `config` lines | `Config.Reader.eval!/2` |
| Cross-node lock | `:global` or DB advisory lock | the server's create-index atomicity |

## Common Pitfalls

1. **Keyless local mirror.** Root `compose.yaml` starts Meilisearch without a master key; tests that create scoped
   keys (D-09, D-30) fail there. Use the keyed `docker run` below, and record it in the CI ledger (D-49). A test
   that needs a key should fail with that instruction, never skip.
2. **Reused index prefixes.** `index_prefix/1` uses `System.unique_integer`, unique per VM only; on a persistent
   server task history from earlier runs survives deletion. Add OS time to new live prefixes.
3. **Unlisted live file.** Add every new `:integration` file to `verify.meilisearch_smoke.ex` and every `:postgres`
   file to `verify.postgres.ex`.
4. **Settings stubs echoing declared values** pass on broken code (note B).
5. **`Req` params merge.** Request params merge with adopter `req_options[:params]` through `Keyword.merge`
   [VERIFIED: deps/req/lib/req.ex:592-601]; pass a keyword list. Upsert also runs for direct `Client` callers
   without `:document_id_field`; use the same default the payload already uses, `:id`.
6. **Queue "not observed" in old tests and callers.** A fake `oban:` module with no inspector now reads as not
   observed. The root Oban-mode tests that read the queue appear to pass an inspector (grep of the operator tests;
   suite not run). The ecommerce `e2e_controller.ex` callers (about `:497` and `:530`) pass
   `oban_inspector: ScrypathEcommerceWeb.E2EObanInspector`, so they are unaffected.
7. **Sanitizing job args** must keep `document_ids`, `repo`, `operation`, `index`, `schema`: retry reads them
   (`recovery_action.ex`). Compare stored strings; never create atoms from them.
8. **Five-second total** (D-22) needs a remaining-budget calculation; per-query timeouts alone allow 14 s.
9. **Fake `total`.** The fixtures fake computes `"total"` from index and type filters. It must apply `statuses`
   first, or an empty window with `total > 0` raises the D-30 "history not visible" error. The server spells the
   filter value `canceled`.
10. **D-35 excludes the creating task** (it is enqueued before `createdAt`), so a just-created target reads `:idle`.
    Count tasks whose `enqueuedAt` is missing or unparseable (fail closed). Newest-per-window is still exact because
    uid order is enqueue order.
11. **Timestamps.** `DateTime.from_iso8601/1` accepts the nanosecond strings and truncates to microseconds
    [VERIFIED: ran]. Compare with `DateTime.compare/2`; compare the raw string for the D-39 re-read.
12. **Struct additions.** Hand-built `%Status{}` sections in ops tests lack new keys; renderers should use defaults.
13. **Guide diagnostics under `--warnings-as-errors`.** Capture with `Code.with_diagnostics/1` and use unique
    module namespaces per run, including planted runs [ASSUMED: not run inside `mix test`, as note F also says].
14. **F-12's skip reason no longer holds.** It skips the Node half because no example file changes; D-14 (and the
    demo fixture) change example files. Run it or record why those files are not its inputs.
15. **`.planning` config files** are dirty in this checkout and not owned by the phase; always commit by explicit path.

## Code Examples

### 1. Client calls
```elixir
# Pattern: lib/scrypath/meilisearch/client.ex run_request/5. 404 arrives as {:error, {:http_error, 404, body}};
# DELETE answers 202 with a task map.
def get_index(index_name, config),
  do: run_request(:get, "/indexes/#{index_name}", [], config, index: index_name)

def delete_index(index_name, config),
  do: run_request(:delete, "/indexes/#{index_name}", [], config, index: index_name)
```

### 2. Age predicate (shared by D-34 and D-39)
```elixir
def not_newer?(%{"createdAt" => target}, %{"createdAt" => live}) do
  with {:ok, t, _} <- DateTime.from_iso8601(target),
       {:ok, l, _} <- DateTime.from_iso8601(live) do
    {:ok, DateTime.compare(t, l) != :gt}
  else
    _ -> :unknown
  end
end

def not_newer?(_target, _live), do: :unknown
```

### 3. Primary key on upsert
```elixir
run_request(
  :post,
  "/indexes/#{index_name}/documents",
  [json: payload, params: [primaryKey: to_string(document_id_field)]],
  config,
  index: index_name
)
```

## Assumptions Log

| # | Claim | Section | Risk if wrong |
|---|-------|---------|---------------|
| A1 | The claim index falls inside D-39's delegation (no new option or error shape), so planning proceeds while telling the maintainer | D-39 | An unwanted server object or delete ships; confirm before 199-03 executes |
| A2 | No conditional delete exists in Meilisearch 1.15 | D-39 | A simpler closure was available |
| A3 | `apply_settings/2` with a non-Meilisearch backend should reuse `{:unsupported_operator_backend, backend}` | Open Question 3 | An error shape the maintainer did not expect |
| A4 | A fresh focused browser run stays promotable under D-34 | demo fixture | Required lane red on the final head |
| A5 | Captured diagnostics do not trip `--warnings-as-errors` | pitfall 13 | Guide test needs a subprocess |
| A6 | Task-size estimates below | Sizing | Executor runs out of context mid-task |

## Open Questions (RESOLVED)

All three were settled on 2026-11-30; nothing here is open.

1. **Claim index acceptance.** RESOLVED by CONTEXT D-52 (maintainer): the claim index is accepted, with its three
   consequences stated in the upgrade notes; no new public option or error shape. Planned in 199-04 Task 2.
   Original note: it meets the letter of D-39. It also adds a temporary index, deletes it, and asks keys
   to cover its name, which is a change in server behavior and risk. Recommendation: proceed, put the three
   consequences in the plan summary and the upgrade notes, and mention it to the maintainer once before 199-03; do
   not ask again if no objection to scope is raised by the planner or checker. If the planner judges the extra delete
   to be new destructive behavior, ask one yes/no question; the "no" branch is the CONTEXT stop.
2. **Plan size** (below). RESOLVED by CONTEXT D-51 (four plans) as amended by D-53 (five plans, the file counts above
   the checker limit and a milestone total of about 8 plans accepted). Original note: splitting needs a yes because
   D-46 locks three plans.
3. **`apply_settings/2` on another backend.** RESOLVED under CONTEXT D-01 and D-07: D-01 allows only three new error
   reasons, so the existing `{:unsupported_operator_backend, backend}` is reused (assumption A3); planned in 199-01
   Task 1. Original note: D-07 is silent and D-01 allows only three new error reasons. Reuse the existing
   `{:unsupported_operator_backend, backend}`; do not invent one.

## Sizing

Three plans fit the **work** and the dependency order (01, then 02, then 03; 03 shares `reconcile.ex` with 02 and the
index helpers with 01). They do not fit the usual two or three tasks per plan [ASSUMED estimates].

| Plan | Suggested tasks (one commit each) | Rough files | Context risk |
|------|----------------------------------|-------------|--------------|
| 199-01 | red tests; settings and drift (D-15 to D-17, fixtures); `apply_settings/2` with client and no-start proof; guides, README, example, D-38, upgrade note; guide proof, planted cases, list guard | about 30 | medium to high |
| 199-02 | red tests; default queue reader with Lite and Postgres proofs; windowed history, flags, errors, live proofs; Mix output and retry lookup; fixtures, ScrypathOps screens and stories; guides | 45 or more | **will not fit one context** |
| 199-03 | red tests; D-39 and D-41 with fakes; primary key; D-34 to D-36 with screens and demo fixture; guides, findings, release notes, PROJECT.md; **close**: local mirror and PR | about 30 plus a long run | high; run the close task in a fresh context |

Largest single tasks: the ScrypathOps and fixtures task in 199-02 (copy contracts, stories, many stubs), the queue
reader with its proofs, and the 199-03 close (the full local mirror is tens of minutes at best and took over two
hours once on a loaded machine, ledger finding 22). If the plan checker rejects the task counts, ask to split 199-02
into a queue plan and a history plan: four plans stays within the phase cap of five, and the milestone count
(4 + 1 + about 2) reaches but does not pass seven.

## Environment Availability

| Dependency | Required by | Available | Version / state | Fallback |
|------------|------------|-----------|-----------------|----------|
| Elixir / OTP | all | yes | 1.19.0 / 28.5 with `ASDF_ELIXIR_VERSION=1.19.0-otp-28 ASDF_ERLANG_VERSION=28.5` (hosted OTP 28.1) | none needed |
| Elixir 1.17 / OTP 26 | compatibility cells | not probed | hosted advisory only | record skip |
| Docker | live proofs, mounted lane | yes | 29.5.2, 8 CPUs | none |
| Meilisearch image `v1.15` | backend lane | yes, cached | 1.15.2 | none |
| Postgres | backend, ops lanes | yes | local server on 5432 accepting; `postgres:16-alpine` cached; port 5434 free | use compose on 5434 |
| Port 7700 | keyed mirror | free at probe time | | pick another port and set the URL |
| Port 5433 | hosted ops default | **held by another project** | do not stop it | `PGPORT=5434` |
| Node / `act` | node tests, workflow dry run | yes | node 26.10.0 | |
| Machine load | timing-sensitive tests | **load average about 47** at probe time | | check `uptime` before long runs; record load timeouts as such |

## Validation Architecture

### Test Framework

| Property | Value |
|----------|-------|
| Framework | ExUnit; Playwright for the mounted lane |
| Config | `test/test_helper.exs` (`:integration` needs `SCRYPATH_INTEGRATION=1`; `:postgres` needs `SCRYPATH_POSTGRES_URL`) |
| Quick run | `mix test test/scrypath/<file>_test.exs` |
| Core lane | `mix verify.core --exclude integration --exclude docs_contract` (committed tree) |
| Package lane | `mix verify.package` (the only lane running `docs_contract_test.exs`) |
| Backend lane | `mix verify.backend` (curated lists only) |
| Contracts, ops, mounted | `mix verify.repository_contracts`, `PGPORT=5434 mix verify.ops_ui`, `mix verify.ecommerce_mounted` |

Curated lists today [VERIFIED: dev/mix/tasks/verify.meilisearch_smoke.ex:24-29, quoted
`"test/scrypath/live_meilisearch_verification_test.exs",` `"test/scrypath/live_operator_verification_test.exs",`
`"test/scrypath/search_many_integration_test.exs",`
`"test/scrypath/meilisearch/settings_hot_apply_integration_test.exs"`; dev/mix/tasks/verify.postgres.ex:30-32,
quoted `"test/scrypath/loader_backfill_postgres_test.exs"`]. The D-44 guard also meets two tagged files in neither
list: `test/release/ops_dependency_boundary_test.exs` (run by `verify.ops_ui`) and
`test/mix/tasks/verify_release_parity_test.exs:106` (run by nothing); allowlist both with reasons.

### Keyed local mirror (record in the CI ledger, D-49)

```bash
export ASDF_ELIXIR_VERSION=1.19.0-otp-28 ASDF_ERLANG_VERSION=28.5
docker run -d --rm --name p199-meili -p 127.0.0.1:7700:7700 \
  -e MEILI_ENV=production -e MEILI_NO_ANALYTICS=true \
  -e MEILI_MASTER_KEY=ci-only-throwaway-master-key getmeili/meilisearch:v1.15
docker compose -p p199 up -d --wait postgres
SCRYPATH_INTEGRATION=1 SCRYPATH_MEILISEARCH_URL=http://127.0.0.1:7700 \
  SCRYPATH_MEILISEARCH_API_KEY=ci-only-throwaway-master-key \
  SCRYPATH_POSTGRES_URL=postgres://postgres:postgres@127.0.0.1:5434 mix verify.backend
docker rm -f p199-meili && docker compose -p p199 down -v && docker system df
```

Single live file: same variables, `mix test --include integration <file>` (or `--include postgres`).

### Requirements and success criteria to tests

`new` means the file does not exist yet; file names are suggestions. SC is the ROADMAP success criterion.

| Req / SC | Behavior | File | Lane | Red on current code? |
|----------|----------|------|------|----------------------|
| PATH-02 / SC2 | golden path fences run live; ordered ids; three planted failures | new `test/scrypath/guide_path_live_test.exs` (**add to smoke list**) | backend | yes |
| PATH-02 / SC2 | scoped key with the documented actions completes the path (D-09) | same file | backend | yes |
| PATH-02 / D-07, D-08 | create-if-missing, no create when present, default wait, no-start run | new `test/scrypath/apply_settings_test.exs`; no-start case in the live file | core; backend | yes (function missing) |
| PATH-02 / SC2 | sibling fences identical, zero diagnostics, fields rule, link; planted in memory | new `test/release/guide_path_contract_test.exs` | core | yes |
| PATH-02 | guide pins, README parity | `docs_contract_test.exs`; `readme_contract_test.exs`, snippet parity | package; core | after edits |
| PATH-03 / SC3 | payload has declared sortables; explicit kept | `meilisearch/settings_test.exs` | core | yes |
| PATH-03 / SC3 | reversed sortables and stop words, atom ranking rules: no drift; reversed ranking rules still drift | `settings_test.exs`, `index_contract_drift_test.exs`, `reindex_test.exs` | core | yes; negative control green |
| PATH-03 / SC3 | live apply, verify, managed reindex | `live_meilisearch_verification_test.exs` | backend | yes |
| PATH-03 / SC3 | upgrade note present | new pin in `docs_contract_test.exs` | package | yes |
| PATH-03 | fixtures without workaround | ops suite | ops-ui | no |
| PATH-04 / SC4 | discarded job returned, no inspector; no instance not observed; engines, testing modes, errors, 500 cut, sanitized | new `test/scrypath/oban/inspect_test.exs` (real Lite) | core | yes |
| PATH-04 / SC4 | explicit inspector and `:inline`/`:manual` unchanged | `operator/failed_work_test.exs`, `status_test.exs` | core | no (guard) |
| PATH-04 | Postgres prefix, `prepare_query` requiring `opts[:oban]` | new `test/scrypath/oban/inspect_postgres_test.exs` (**add to `@postgres_tests`**) | backend | yes |
| PATH-04 | compiles without Oban | `mix verify.no_optional_deps` | core | no (guard) |
| PATH-05 / SC5 | window order and race, bulk cancel, no `indexSwap`, hidden history | `meilisearch/tasks_test.exs` | core | yes |
| PATH-05 / SC5 | 1,200 plus 1 for status, failed work, reconcile; planted empty-partial; flags | `operator/{status,failed_work,reconcile}_test.exs` | core | yes |
| PATH-05, D-25, D-31 | Mix output and JSON | `mix_tasks/operator_tasks_test.exs` | core | yes |
| PATH-05 / SC5 | live 1 failure then 1,200 additions; scoped key | `live_operator_verification_test.exs` | backend | yes |
| D-32, D-33 | screens state not observed, partial is not a warning, new errors do not crash; retained evidence copy | ops LiveView, component, story and fixture tests | ops-ui | yes |
| PATH-06 L1 / SC5, SC7 | second managed reindex succeeds | `reindex_test.exs`; live file | core; backend | yes |
| PATH-06 L2 / SC7 | cutover `:completed` after a real swap (pins `createdAt` moving); eligibility blocks | `reconcile_test.exs`; live; `promotion_eligibility_test.exs` | core; backend; ops-ui | yes |
| PATH-06 L3 | retry picks the retryable row | `operator_tasks_test.exs` | core | yes |
| PATH-06 L4 | every named `mix scrypath.*` exists | new `test/release/mix_task_reference_contract_test.exs` | core | yes |
| PATH-06 L5 | no reindex action; completed falls through | `reconcile_test.exs` | core | yes |
| D-35 | history from an earlier incarnation ignored | `reconcile_test.exs`; live | core; backend | yes |
| PATH-07 / SC6 | request carries `primaryKey` | `meilisearch_test.exs` | core | yes |
| PATH-07 / SC6 | tenant schema syncs fresh; slug schema keeps two documents; note present | live file; docs pin | backend; package | yes |
| PATH-08 / SC7 | D-39 matrix, claim, D-41 order | `reindex_test.exs` | core | cleanup yes; race tests green (guards) |
| PATH-08 / SC7 | first reindex with no live, second succeeds, planted newer refused and kept | live file | backend | yes |
| D-44 | every tagged file is listed or allowlisted; planted gap | new `test/release/integration_list_contract_test.exs` | core | no (planted proof) |
| SC1, PATH-01 | red evidence before each fix | `199-REPRO.md`; the test-only commit precedes the fix in `git log` | record | n/a |
| SC5 leads | each lead has a recorded result | `199-FINDINGS.md` | record | n/a |
| FLOW-01 | no release merge | release PR left open; `199-RELEASE.md` | decision | n/a |
| FLOW-02 | no dependency change | `git diff --exit-code origin/main...HEAD -- mix.exs mix.lock scrypath_ops/mix.exs scrypath_ops/mix.lock` (example locks too) | local | guard |
| FLOW-03 | config files never staged | `git diff --name-only origin/main...HEAD -- .planning/config.json .planning/state.json .impeccable/config.json` prints nothing (true today) | local | guard |
| FLOW-04 | milestone-end review | after Phase 201 | not in 199 | n/a |

### Red-first order (D-43)

Each plan's first commit holds only tests and test support, formatted and compiling, with new failures only. Guard
and negative-control tests (green on current code) may be in it; label them in `199-REPRO.md`. Prefer assertions on
behavior over a missing function or struct key. A guide red test should run the fences that exist today and treat
the settings fence as optional, so it fails on search behavior. Never push a red head, rebase or amend after
recording a SHA.

### Sampling rate

- **Per task commit:** `mix format --check-formatted` and the changed test files; `mix test test/release` after any
  guide edit.
- **Per plan:** operator, Oban, Meilisearch and reindex units; keyed `mix verify.backend` when a live file changed;
  `mix verify.no_optional_deps` in 199-02; `mix verify.ops_ui` after any `lib/`, `fixtures/` or `scrypath_ops/`
  change that screens read.
- **Phase gate, on the committed head, in note F's order:** format, changed tests, contracts, units,
  `verify.no_optional_deps`, keyed `verify.backend`, `MIX_ENV=test mix dialyzer`, `scripts/ci/pre_push.sh`,
  `verify.package`, `verify.core`, `verify.repository_contracts`, `verify.ops_ui`, one `verify.ecommerce_mounted`.

### Wave 0 gaps

- [ ] `test/support/guides.ex` (199-01 red commit)
- [ ] the eight new test files the plans create (five in 199-01, two in 199-02, one in 199-04; the table above predates the plan split), with three curated-list entries
- [ ] stateful fake index client for D-39; fake `get_index` / `delete_index` additions
- [ ] a "requires a keyed server" helper in `test/support/meilisearch_integration.ex`
- Framework install: none

## Security Domain

| ASVS category | Applies | Control |
|---------------|---------|---------|
| V2 Authentication | yes (server keys) | keyed tests; document scoped actions, never the master key |
| V3 Session Management | no | |
| V4 Access Control | yes | scoped keys: 403 on claim or delete must not widen behavior; hidden history is an error (D-30) |
| V5 Input Validation | yes | stored Oban args are untrusted; no atom creation; keep only safe keys (D-24) |
| V6 Cryptography | no | |
| V7 Errors and logging | yes | no URL, document data, stack frames or exception message in results or errors (D-24) |

| Threat | STRIDE | Mitigation |
|--------|--------|------------|
| Deleting an index the caller did not mean to | Tampering | default-name check, age rule, claim, re-read; tests for custom and live-named targets |
| Credentials in job args or error text | Information disclosure | allowlisted args, first error line only |
| Unbounded queue or task reads | Denial of service | 500 rows, 100k completed window, 2 s and 5 s budgets, per-status limits |
| False "all clear" | Repudiation of failures | observed flags, truncation flags, hidden-history error |

## Sources

### Primary (HIGH)
- Repository source and tests at `d69b32dc` (paths and lines above).
- `release-please@17.6.0` published package: `build/src/commit.js`, `strategies/base.js`,
  `versioning-strategies/default.js`, `changelog-notes/default.js`, `README.md`; action manifest at the pinned commit
  (https://github.com/googleapis/release-please-action).
- Keyed Meilisearch 1.15.2 probe (task-scoped container, removed; Docker volume count unchanged).
- Locked dependency source: `deps/req/lib/req.ex`, `deps/oban/lib/oban/registry.ex`.
- `Mix.Tasks.Release` moduledoc, Elixir 1.19.0.

### Secondary
- `.planning/research/199-discuss/A` to `G` (their live runs are cited, not repeated).

### Not run
No Mix test suite or verify lane; no release-please execution (permission denied); no real `mix release`; no browser
lane.

## Metadata

**Confidence:** stack HIGH (no change); architecture and anchors HIGH; D-39 design MEDIUM; release behavior HIGH from
source, unconfirmed at runtime; pitfalls HIGH where marked verified; sizing MEDIUM.
**Valid until:** 2026-12-14, or the first merge to `main` that touches `lib/`, the release workflow or
`release-please-config.json`.
