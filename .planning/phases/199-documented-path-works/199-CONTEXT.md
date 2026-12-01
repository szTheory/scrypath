# Phase 199: Documented path works - Context

**Gathered:** 2026-11-30
**Status:** Ready for planning

<domain>
## Phase Boundary

An adopter who follows `guides/golden-path.md`, `guides/getting-started.md` or
`guides/phoenix-walkthrough.md` against a keyed Meilisearch gets a working filtered and sorted search,
and Scrypath's status, failed-work, reconcile and reindex behavior is truthful about the Oban queue,
long task histories and which index holds the newer data.

Requirements: PATH-01 to PATH-08 and FLOW-01 to FLOW-04. PATH-07 and PATH-08 were added by this
discussion with the maintainer's approval. Phase 199 ends at release point 1.

**How to read this file.** Decisions below are locked. Brackets point into the research notes under
`.planning/research/199-discuss/`: `[A-01]` is decision A-01 in note A. Area D's own IDs are written
`[Dn-01]` so they do not clash with this file's `D-` numbers. Where a note and this file disagree,
**this file wins** (see "Overruled in the notes").

**Evidence level.** The golden path failing, the four reindex and promotion defects, the primary-key
loss, ignored app defaults, dropped settings keys, the atom `ranking_rules` failure and the unsent
`sortable:` were each reproduced against a keyed Meilisearch 1.15.2 by a researcher and again by an
independent reviewer. PATH-06 leads 3, 4 and 5 were run once. These runs are not the PATH-01 red tests;
execution still writes those.
</domain>

<decisions>
## Implementation Decisions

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

### Planning answers (maintainer, 2026-11-30, after research)

- **D-51:** **Four plans**, replacing the count of three in D-46: `199-01` documented path; `199-02` Oban
  queue reading; `199-03` long task history; `199-04` reindex, promotion and close. Research estimated that
  the original operator-truth plan would not fit one executor context
  ([199-RESEARCH.md](199-RESEARCH.md), "Sizing"). They run one at a time in that order. Scope, the single
  PR and the single release are unchanged. **Read older plan labels this way:** `199-02` elsewhere in this
  file means `199-02` or `199-03` by topic (D-37 ships with the queue reader), and `199-03` means `199-04`.
  D-28 and D-34 now sit in different plans but still ship in the same PR.
- **D-52:** The concurrent-rebuild guard in D-39 is closed with a temporary claim index, as designed in
  [199-RESEARCH.md](199-RESEARCH.md), "D-39: closing the check-then-delete race". Accepted consequences,
  which the upgrade notes must state: a short-lived empty index appears during cleanup; a key limited to
  exact index names cannot create it, so the rerun refuses as it does today; a crash or unknown delete
  outcome between claim and delete leaves the leftover for manual deletion. No new public option or error
  shape.
- **D-53:** **Five plans**, replacing the count of four in D-51, after the plan check found the last plan too
  large: `199-05` takes the close and release point 1 steps (the full local mirror, the single PR, the
  release PR check, the release decision and the post-yes verification) out of `199-04`, which keeps the
  reindex, promotion, id, findings and release-notes work. It runs after `199-04`. Also accepted: each plan's
  file count above the checker's limit of 15 (about 31 to 40 files, partly because each plan commits its
  failing tests first), and a milestone total of about 8 plans, past the FLOW-02 "re-ask beyond 7" line.
  No scope is added; the single PR and single release are unchanged. Also accepted (maintainer,
  2026-11-30, at the plan-check round limit): `199-01` to `199-04` estimated at about 1.4 to 1.5 times the
  per-plan working-context budget. Recorded afterwards under the same exception: the approved extra fix pass
  added copy-rule files, taking `199-04` to 41 listed files.

- **D-54** (maintainer, 2026-11-30, during execution, on finding N2): ScrypathOps blocks promotion when the
  sync mode uses the Oban queue and the queue was not read. `PromotionEligibility` returns
  `{:blocked, :oban_queue_not_observed}` and the screen says queued and failed sync jobs are unknown.
  `:inline` and `:manual` (`not_observed_reason: :sync_mode`) are never blocked by this. A queue section
  without `observed?: true` otherwise blocks (fail closed, as in D-34). Known failed or pending work keeps
  its own reason and wins over this one. Accepted cost: where ScrypathOps cannot read the running Oban
  instance, its promote button stays blocked until it can. Plan `199-04` (Task 1 red, Task 3 fix).

- **D-55** (maintainer, 2026-12-01, narrows D-54): when the queue was not read because the Oban engine is not
  supported (`not_observed_reason: :unsupported_engine`, which includes Oban Pro's engine and MySQL),
  promotion stays available and the screen says the queue was not checked; it never says the checks are clear.
  Pending and failed work known from other checks still blocks. Every other unread reason except `:sync_mode`
  still blocks as in D-54. Reason: only Basic and Lite engines are read (D-20), so D-54 alone would have
  removed the promote button for those apps for good. Added to `199-04` after its summary.
- **D-56** (maintainer, 2026-12-01, finding N6): ship 0.4.0 without a code fix for index-limited API keys that
  cannot read a swap task. The guides and release notes tell adopters to use a key whose index list is `*` for
  reindex with cutover and for promotion. Revisit on an adopter report, or with the next change to reindex or
  promotion.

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
- **D-46:** **Plan slicing** [F-08] (the count of three is replaced by **D-51**: four plans, with the middle
  one split): `199-01` documented path (D-07 to D-17, D-38, guide proof, list guard);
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
prepared index. The screen no longer allows promoting old data back, and no longer allows promotion while
the Oban queue was not read (D-54), except on an unsupported Oban engine, where it warns (D-55). Keys need `indexes.get` (and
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

</decisions>

<canonical_refs>
## Canonical References

**Downstream agents MUST read these before planning or implementing.** Read this file first, then the note
for the plan's area.

### Scope and rules
- `.planning/ROADMAP.md` — Phase 199 success criteria, standing rules, release sequencing
- `.planning/REQUIREMENTS.md` — PATH-01 to PATH-08, FLOW-01 to FLOW-04
- `.planning/research/v1.50-prep/SYNTHESIS.md`, `B-correctness.md`, `C-adopter-ready.md`, `D-agent-cli.md`
  (static reading; superseded where this discussion ran the code)
- `.planning/reference/FAN-OUT-BOILERPLATE.md`, `.planning/reference/CI-EFFICIENCY.md`,
  `.planning/reference/ROLLING-ROADMAP.md`
- `AGENTS.md`, `CONTRIBUTING.md`, `docs/releasing.md`

### Research notes (`.planning/research/199-discuss/`)
- `A-guide-path-and-settings-step.md` — fences, microcopy, error table (plan 01)
- `B-sortable-and-set-comparison.md` — merge and comparison, server behavior, upgrade wording (plan 01)
- `C-oban-queue-observation.md` — reader design and evidence (plan 02)
- `D-long-task-history.md` — windows, flags, server pagination behavior (plan 02)
- `E-leads.md` — lead reproductions, failing-test sketches, findings-note shape (plans 01 to 03)
- `F-proof-slicing-release.md` — red evidence, lanes, slicing, release checklist (all plans)
- `G-adversarial-review.md` — independent verification, conflict rulings, vacuous-test traps (all plans)

### v1.37 SAFE-05
- `.planning/milestones/v1.37-REQUIREMENTS.md` — bounded task pagination with explicit partial observation;
  D-27 to D-29 keep it
</canonical_refs>

<code_context>
## Existing Code Insights

### Reusable Assets
- `lib/scrypath/meilisearch/settings.ex` `resolve/2` and its filterable merge — model for D-15
- `lib/scrypath/meilisearch/tasks.ex` paginator and `wait_for_task/2` — reuse for D-07 and D-27
- `lib/scrypath/oban/enqueue.ex` instance lookup and rescue — pattern for D-19
- `test/support/oban_sqlite_repo.ex`, `oban_sqlite_migration.ex` — real Lite instance for D-26
- `test/support/meilisearch_integration.ex` — keyed live helpers
- `test/support/docs/` snippet parity (`SnippetParity.fences/1`) — base for D-45
- `lib/scrypath/meilisearch/client.ex` — upsert (D-40) and the new get-index call (D-34)

### Established Patterns
- `mix verify.backend` runs only the files listed in `dev/mix/tasks/verify.meilisearch_smoke.ex` and
  `verify.postgres.ex`; an unlisted integration file silently never runs
- Oban is optional: guard references and run `mix verify.no_optional_deps`
- Docs contract tests pin guide sentences and run only in the `package` lane

### Integration Points
- `lib/scrypath/operator/{status,failed_work,reconcile}.ex` — shared by D-27 to D-31 and D-34 to D-36
- `lib/scrypath/reindex.ex` — D-39, D-41
- `lib/scrypath/cli/operator_task.ex` — D-25, D-31, D-37
- `scrypath_ops/lib/scrypath_ops/promotion_eligibility.ex` and the sync, drift, health and control room
  screens; `fixtures/scrypath_fixtures/`

### Vacuous-test traps
Stubs that echo declared settings back as applied; fakes that ignore `statuses`; an inspector that bypasses
the new reader; seed order equal to sort order; integration files no list runs; promotion rules proven only
on fakes; planted mutations that did not change the source; reused index prefixes inheriting failed-task
history.
</code_context>

<specifics>
## Specific Ideas

Maintainer's standing preferences for this phase: one coherent recommendation per point, follow it, and ask
only for public API, destructive behavior, scope, risk or cost; no new runtime dependency; cheap checks
before long suites; never claim more than the checks prove.
</specifics>

<deferred>
## Deferred Ideas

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
</deferred>

---

*Phase: 199-documented-path-works*
*Context gathered: 2026-11-30*
