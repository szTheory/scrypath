# Phase 199 release point 1

Evidence for the single Phase 199 pull request, the release pull request and the release decision.

## Pre-push lanes

Run on 2026-12-01 (UTC) on an Apple-silicon Mac, Elixir 1.19.0 and OTP 28.5 (hosted uses OTP 28.1), one at a
time in the order below, load average between 3 and 7. Services, all task-scoped: `p199-meili` (Meilisearch
v1.15, production mode, keyed) on 7700, `p199-meili-example` (the same image without a key, as the
`phoenix-example` job runs it) on 7702, and the `p199` Compose Postgres on 5434.

A first run on `ccaddb2e` was stopped by the executor after its third step, to correct an upgrade-note
sentence in `guides/drift-recovery.md` before the lanes covered it (commit `e5d14b5e`). Every row below is
from the rerun, from step 1, on that commit.

| # | Command | Result | Seconds |
|---|---|---|---|
| 1 | `mix format --check-formatted`, root and `scrypath_ops` | pass | 1 |
| 2 | changed root test files (`mix test <files>`) | 421 tests, 0 failures (38 excluded) | 11 |
| 3 | changed `scrypath_ops` test files (`PGPORT=5434`) | 313 tests, 0 failures | 8 |
| 4 | `mix test test/release` | 188 tests, 0 failures (3 excluded) | 46 |
| 5 | operator, Oban, Meilisearch, reindex, apply-settings and mix task units | 473 tests, 0 failures (6 excluded) | 14 |
| 6 | `mix verify.no_optional_deps` | pass | 1 |
| 7 | keyed `mix verify.backend` with Postgres | pass: live files 6, 7, 1, 1, 10 and 10 tests; Postgres 1 property and 15 tests, plus 5 | 18 |
| 8 | `MIX_ENV=test mix dialyzer` | 0 errors | 2 |
| 9 | `scripts/ci/pre_push.sh` | 11 passed, none skipped | 58 |
| 10 | `mix verify.package` | 147 tests, 0 failures | 47 |
| 11 | `mix verify.core --exclude integration --exclude docs_contract` | 6 properties, 1513 tests, 0 failures (141 excluded); docs and the build without Oban | 438 |
| 12 | `mix verify.repository_contracts` | 184 tests, 0 failures | 381 |
| 13 | `node scripts/ci/ui_literal_policy.cjs` and the five `scripts/ci/*.test.cjs` files of the CI Node step | policy exit 0; 162 tests, 0 failures. Run because example files changed | 586 |
| 14 | `mix verify.phoenix_example`, then `--package` (`PGPORT=5434`, the keyless server) | 18 tests, 0 failures, each | 36 |
| 15 | `PGPORT=5434 mix verify.ops_ui` | pass: dependency boundary 3 tests; ScrypathOps 2 doctests and 855 tests, 0 failures. The local Postgres logged `too many clients already` again | 231 |
| 16 | `mix verify.ecommerce_mounted` | pass; the wrapper reports no container, network or volume left | 445 |

The `verify.backend` output names `guide_path_live_test.exs` (10 tests), `inspect_postgres_test.exs` (5),
`live_operator_verification_test.exs` (7) and `reindex_live_test.exs` (10), so the curated live files ran.

The mounted lane ran with `E2E_PROJECT_NAME=p199_mounted`, a task-scoped `BUILDX_CONFIG` outside the tree
and `E2E_DOCKER_TIMEOUT_SECONDS=1800` (the local default is 900; no assertion changes, and the run fit the
default). `mix verify.repository_contracts` needed no extra permission to write `FETCH_HEAD` here.

Outside the required list, on the same head:

- Website build and checks, because `README.md`, `guides/` and `docs/` trigger the Website workflow:
  `npm run build` and `npm run check` (runner Chrome channel), 101 checks, none failed. Screenshot capture
  skipped itself because the tree holds local config edits.
- Demo app `mix test` against the keyless server: 43 tests, 0 failures. The five HTTP 401 failures reported
  in 199-04 came from running it against a keyed server; the demo config carries no key, and the CI ecommerce
  lanes start Meilisearch without one. No CI job runs this suite.

Not run, with reason:

- Elixir 1.17 compatibility cells: that toolchain is not available locally. Advisory in CI.
- `deep-quality` as a whole: advisory; its Hex audit is red on a known upstream cause. Dialyzer ran (row 8).
- Full `ecommerce-e2e` and `coverage`: advisory, scheduled or dispatched lanes outside the required list.

Guards on the same head: no `mix.exs` or lock file differs from `origin/main`; none of the three local config
files is in the branch diff; no added line or commit message holds a home path or the local account name; no
file deleted; `git worktree list` shows only the main checkout and the retained preview worktree.

lanes_sha: e5d14b5ee33eb954dd5e0770067090d019fd13eb

## Rendered review

Source `e5d14b5ee33eb954dd5e0770067090d019fd13eb`. Capture directory (local, ignored by Git):
`examples/scrypath_ecommerce/ui-review-artifacts/2026-12-01-p199-catalog/`.

Two kinds of capture, each at 1440 and 390 px in light and dark:

- **Catalog stories** (32 images): the component catalog served from this checkout on `127.0.0.1:4023`, its
  welcome page printing HEAD `e5d14b5ee33e`; stopped afterwards, port free. The retained preview and its
  storybook were not touched.
- **Test-rendered states** (52 images under `test-html/`, 13 states): for states with no story. These are a
  **visual-capture gap**, narrowed but not closed: the HTML the screen tests render (the shared copy-surface
  fixtures, in a scratch copy of the committed tree), wrapped with the committed stylesheet and fonts, with no
  host JavaScript and the offline connection flashes hidden. They show layout and copy, not behavior.

| State | Capture or gap |
|---|---|
| Control room: no failures found, queue unread | `test-html/control_room.unread_oban_queue` |
| Search health verdict: queue unread and no other failed check | gap: the captured page also has a row that fails its check, so its verdict reads "could not be fully checked"; covered by screen tests only |
| Search health row: queue unread | `test-html/posture.unread_oban_queue` |
| Search health row: retained queue evidence after a failed refresh | gap |
| Search health row errors "Could not read the Oban queue." and "The Oban queue was not read." | gap |
| Failed sync: queue unread, no rows | `test-html/failed_sync.unread_queue` |
| Sync and index: sync check with the queue unread | `test-html/sync_drift.unread_oban_queue` |
| Search health row: long history read in part | story `areas/health_schema_row`, `logistify_long_history_partial` |
| Search health row: unreadable backend | story `areas/health_schema_row`, `logistify_unreadable_backend_not_checked` |
| Search health verdict: unreadable backend | story `areas/health_verdict`, `logistify_unreadable_backend` |
| Failed summary: unreadable backend | story `areas/failed_summary`, `logistify_unreadable_backend_load_error`; `test-html/failed_sync.scoped_load_error` |
| Search health row: history the key cannot see | `test-html/posture.history_not_visible` |
| Failed sync, Sync and index and Control room with a hidden history | gap (finding N5) |
| Whole screens, unchanged variations | stories `screens/failed_sync` and `screens/search_health`, two variations each |
| Sync and index: promotion blocked, prepared index not newer, with the "previous data" sentence | `test-html/sync_drift.promotion_blocked_not_newer` |
| Sync and index: promotion blocked, queue unread | `test-html/sync_drift.promotion_blocked_queue_unread` |
| Sync and index: "Promotion available, queue not checked" | `test-html/sync_drift.promotion_queue_not_checked` |
| Sync and index: ready for promotion; swap accepted; caught up | `test-html/sync_drift.ready`, `sync_drift.promotion_accepted`, `sync_drift.caught_up` |
| Help: zero-downtime reindexing | `test-html/help.default` |
| Promotion confirmation dialog; loading states; system theme | gap |

**What holds.** Each new state says only what was read: no screen calls an unread queue clear. The promotion
notice sits between the prepared index and the button, and the button is disabled in both blocked states and
enabled with a warning on an unsupported engine. No capture is wider than its viewport, so nothing overflows
sideways at 390 px. Text was readable in both themes by eye; this step measured no contrast ratios. No new copy
says "surface"; the copy rules test ran inside `verify.ops_ui`.

**Findings, ranked by task impact** (detail in [199-FINDINGS.md](199-FINDINGS.md); none fixed here):

| ID | Finding | Blocks an operator task? |
|---|---|---|
| N14 | "Ready for promotion" can show during a running reindex, with no instruction to wait for the call to return | no; it allows a harmful action |
| N15 | Where ScrypathOps cannot read the Oban instance, promotion stays blocked and nothing says how to unblock it | **yes, promotion in that setup** (the block is accepted; the way out is undocumented) |
| N16 | After a successful promotion the screen reads like a failure | no |
| N17 | On an unsupported engine the confirmation does not repeat the "queue not checked" warning | no |
| N18 | A key that cannot read history is told to refresh | no |
| N19 to N21 | Unread-queue wording on Failed sync, Search health and Sync and index | no |
| N22, N23 | Older layout and copy defects seen while reviewing | no |
| N24 | The catalog does not serve the sidebar wordmark | no (review tool only) |

In-thread critique; no independent or maintainer approval is claimed.

### UI-REVIEW.md route on merged main

The route ran in two parts on 2026-12-01. The first, after the merge and before the release decision, stopped
before the web service (below, "First attempt"). The second, after 0.4.0 was published, finished it once the
maintainer answered "Yes, start it" in the main session: start the preview and run the screen review against
the merged code. That is the record this subsection keeps: **the route is complete.**

- Preview checkout `.claude/worktrees/ui-experience-reconciliation`, branch `ui/next`, Compose project
  `scrypath_ecommerce`.
- Pending local work: the untracked `examples/scrypath_ecommerce/priv/playbooks/my-search.json`, the only
  pending file. The merge does not touch it, and its SHA-256 (begins `3c8de6b45b9b`) is the same afterwards.
- Fast-forward only (`git merge --ff-only origin/main`): old HEAD `f43f24917c93bdf2badb32cc2a0ffa0fbf5151d4`,
  new HEAD `88f9e4c1e95562ef5fc534e40d56f7688700ac1b` (current `origin/main`). Nothing stashed, reset or
  discarded.
- Storybook: the process on 4013 was confirmed as this checkout's (its pid file and working directory), stopped
  with the recorded `stop` command and started with the recorded `start` command on 4013. Its welcome page
  prints `main@88f9e4c1e955`, HEAD `88f9e4c1e955`, dirty (the untracked file).
- Web service: Postgres and Meilisearch were started from their existing stopped containers, and only the web
  container was recreated (`--no-deps --force-recreate`, no image build) with `compose.yaml`, `compose.dev.yaml`
  and `compose.preview.yaml`, so `DEMO_SEED_ON_START=0` and no seed ran. All three migrations were already
  applied. Volumes were kept.

| Rows (`scrypath_ecommerce_dev`) | products | tenants | categories | variants | oban_jobs | saved searches | migrations |
|---|---|---|---|---|---|---|---|
| Before the start (19:42 UTC) | 19 | 3 | 8 | 21 | 10 | 3 | 3 |
| After the start, about 4.5 minutes up (19:47) | 19 | 3 | 8 | 21 | 10 | 3 | 3 |
| After the review run (19:51) | 19 | 3 | 8 | 21 | 10 | 3 | 3 |

The counts did not change, so the stop condition never applied. By state, `oban_jobs` is 5 `executing`, 2
`retryable` and 3 `discarded` in all three counts, and the two Meilisearch indexes still hold 19 and 21
documents.

**The three discarded jobs were not deleted, which corrects the first attempt's prediction.** That attempt
expected the demo's pruner (`max_age` seven days) to delete them within about a minute. They were still there
about four and a half minutes after the start and after the review. The Oban 2.24.2 pruner
(`deps/oban/lib/oban/engines/basic.ex`, `prune_jobs`) deletes a discarded job only when `discarded_at` is set
and older than `max_age`, and these seeded rows have `discarded_at` empty. The database dump taken in the
first attempt is unused and is left where it was (`ui-review-artifacts/2026-12-01-p199-preview-backup/` in the
preview checkout, ignored by Git).

`npm run ui:preflight` on the refreshed checkout, with the preview on 4002 (exit 0, `ok: true`):

```
runtime: container scrypath_ecommerce-web-1, source_match true, main_included true, main_ref 88f9e4c1e955
preview (4002): ok true
storybook: ok true, main 88f9e4c1e955 = remote main, HEAD 88f9e4c1e955, no errors
pending_work: ?? examples/scrypath_ecommerce/priv/playbooks/my-search.json
```

`npm run ui:review` then wrote
`examples/scrypath_ecommerce/ui-review-artifacts/2026-12-01T19-47-07-250Z/` in the preview checkout (ignored by
Git; source `88f9e4c1`, tree fingerprint begins `34a718d24b97`): 72 of 72 captures, 0 mechanical findings, no
page errors, design review pending (`review.json` untouched; no baseline updated). Axe's "incomplete" (could not
decide, not a violation) list names the same active-navigation label for contrast on all eight screens, and an
`aria-valid-attr-value` entry on Search; both are kept as unknowns, not examined further here.

**What I looked at.** The run covers eight screens (storefront, Control room, Search health, Failed sync work,
Sync and index, Search, Manage saved searches, Help) at 1440, 768 and 390 px in light, dark and system-dark.
Opened by eye: the full-page image of every screen at 1440 light; Search health at 390 dark, Sync and index at
390 light and 1440 dark, Failed sync at 390 dark, and the 390 compact navigation. Copy read in full: Control
room, Search health, Failed sync, Sync and index and Help at 1440 light. Page errors and Axe results were
read across all 72. **Not opened:** the 768 px and system-dark images, the hover and focus images, and the
copy of the storefront, Search and Manage saved searches (their text was not read, only their images).
Nothing was submitted, retried, promoted or saved.

**Which Phase 199 states the preview's data shows.** Few. The demo runs ScrypathOps with a test inspector that
reads the Oban queue, so the queue is never "not read", and the preview's Meilisearch has no prepared
(`__reindex`) index.

| Phase 199 state | In the preview? |
|---|---|
| Help: zero-downtime reindexing, "Promote only after your reindex call has returned", the unread-queue block and its exception | **Yes**, the text is static (`help--*--copy.json`) |
| Sync and index with no prepared index ("No reindex in progress"), and the settings-difference message | **Yes**, for `Product` (live index does not filter on `tenant_id`) |
| Control room, Search health and Failed sync with the queue read: counts, retained "no completed job in available history", per-stage rows | **Yes**, but this is the unchanged populated form, not a Phase 199 state |
| Promotion available, queue not checked; promotion blocked (queue unread, prepared index not newer); ready for promotion; swap accepted; caught up | **No**, catalog and test-render captures only (no prepared index) |
| Unread queue: Control room "no failures found", Search health verdict and row, Failed sync with no rows, Sync and index sync check | **No**, catalog and test-render captures only |
| Partial history ("long history read in part"), history the key cannot see, unreadable backend | **No**, catalog and test-render captures only |
| Promotion confirmation dialog, loading states, system theme | **No**, still a gap |

**Findings** (detail in [199-FINDINGS.md](199-FINDINGS.md), N26 to N29; none fixed here). **None blocks an
operator task.** The one task-blocking finding of the phase is still N15, which this preview cannot show.

| ID | Finding | Blocks a task? |
|---|---|---|
| N26 | The storefront says "Search unavailable ... Check Search health", but Search health does not show the cause (the live index cannot filter on `tenant_id`); only Sync and index does | no; a detour |
| N27 | The settings-difference message and the Help section it links to do not name `Scrypath.apply_settings/2` | no |
| N28 | On short screens the page scrolls by the header's height and the sidebar stops short | no |
| N29 | At 390 px the Search health schema header lays out its label and value pairs differently (confirms N22) | no |

Not examined: five seeded jobs have sat in `executing` since 2026-11-19 and the screens count them as pending;
I did not check whether the demo's test inspector or the library does that. The N23 "no space" in "No reindex in
progress.About zero-downtime reindexing" does not appear in the live preview, where the sentence has its space;
it was seen only in the test-rendered captures, so that part of N23 may come from the capture path.

**Still running** (left for the maintainer to look at): the preview on `http://127.0.0.1:4002` (the Compose
project's three containers, healthy) and the storybook on `http://127.0.0.1:4013`.

In-thread critique; no independent or maintainer approval is claimed.

**First attempt** (after the merge, before the release decision). The preview checkout went from `68df9243` to
`f43f2491`, the storybook was restarted on 4013, and the web service was **not** started. The three containers
had been stopped about four days. Row counts were taken with Postgres alone and were the same as above. The
executor stopped before starting the web service because it expected the pruner to delete three discarded
jobs (the prediction corrected above), saved a `pg_dump`, and ran `npm run ui:preflight`, which refused with
"Review URL does not match the verified preview container's published loopback port" because the service was
stopped; that refusal was not bypassed. That attempt produced no review run and no new finding.

## Fix pull request

[#200](https://github.com/szTheory/scrypath/pull/200), title
`fix: make the documented search path work and report sync state truthfully`, head
`ac21717a6b3c2f60f37692c086a20e67cd81e219`, opened 15:58 UTC. The body check passed: each override marker once,
`Release-As: 0.4.0` last inside the block, the closing marker last in the body, no internal id.

| Check on the exact head (CI run 46685482587; Website run 46685482568) | Result | Seconds |
|---|---|---|
| core (required) | pass | 478 |
| package (required) | pass | 103 |
| repository-contracts (required) | pass | 600 |
| backend (required) | pass | 71 |
| ecommerce-mounted (required) | pass | 923 |
| ops-ui (path-scoped) | pass | 512 |
| build-and-check (Website) | pass | 72 |
| compatibility (advisory), four cells | pass | 466 to 536 |
| phoenix-example (advisory) | pass | 86 |
| deep-quality (advisory) | **fail**, dependency audit only; see "Open items" | 275 |

Squash-merged at 16:16 UTC as `f43f24917c93bdf2badb32cc2a0ffa0fbf5151d4`. The merged commit message carries the
override block, and its tree is identical to the pull request head. Checks on the merged pull request: no
non-`.planning` path differs between `lanes_sha` and the head; the body, the 57 commit messages and the added
lines hold no home path and no local account name.

## Main after the merge

- CI run 46689115805 on `f43f2491`: **failed**. `ecommerce-mounted (required)` failed although its proof passed
  (5 browser tests, "Docker verifier passed"): the verifier has one 900 second budget for image builds, tests
  and evidence collection, the step took 864 seconds (578 on the pull request, same tree), and evidence
  collection ran past its deadline, so cleanup reported failed. Every other required job passed. Not rerun and
  not fixed: a fix means another merge to main, which is on hold until the release decision.
- Website run 46689116026: build, check and deploy passed.
- Release Please run 46689115712: opened the release pull request; its publish job was skipped.

## Release pull request

[#201](https://github.com/szTheory/scrypath/pull/201), title `chore(main): release scrypath 0.4.0`. The title,
`mix.exs`, `.release-please-manifest.json` and the changelog heading read 0.4.0, and the 17 changelog bullets
match the 17 override lines. No recovery was needed.

One commit was added to the bot's `22790f4a`: `5bacb9ebe742ca6f4fb652887ddb46491adb65a6` (upgrade notes under the
0.4.0 heading, install lines to `~> 0.4`, the two tests that pin them, and the claim owner map). It differs from
the plan in one file. The first version of the commit, never pushed, failed the local `core` lane because
`.planning/reference/CLAIM-OWNER-MAP.md` also pins the install line; `docs/releasing.md` does not name that file.
The fix was folded into the same commit.

| Local command on `5bacb9eb` | Result | Seconds |
|---|---|---|
| `mix test` on the readme, install line, docs and phase 99 contract files (on the staged tree) | 126 tests, 0 failures | |
| `mix verify.package` | 147 tests, 0 failures | 47 |
| `scripts/ci/pre_push.sh` | 11 passed | 58 |
| `mix verify.core --exclude integration --exclude docs_contract` | 6 properties, 1513 tests, 0 failures (141 excluded) | 453 |
| `mix verify.repository_contracts` | 184 tests, 0 failures | 418 |
| `PGPORT=5434 mix verify.ops_ui` | boundary 3 tests; 2 doctests and 855 tests, 0 failures | 332 |

On the first version (`a8334d14`), whose only difference is that planning file, keyed `mix verify.backend`
passed (18 s) and the website build and 101 checks passed. Not run for this commit: the mounted lane and the CI
Node step (the commit and the version bump touch none of their inputs beyond `mix.exs`'s version), and the
Elixir 1.17 cells.

Pushed once (17:20 UTC), which started the pull request's CI. Nothing more goes to the release branch before the
decision, and nothing else has been merged to `main`.

| Check on `5bacb9eb` (CI run 46702096681; Website run 46702096955) | Result | Seconds |
|---|---|---|
| core (required) | pass | 513 |
| package (required) | pass | 175 |
| repository-contracts (required) | pass | 600 |
| backend (required) | pass | 122 |
| ecommerce-mounted (required) | pass (proof step 594 s) | 929 |
| ops-ui (path-scoped) | pass | 524 |
| build-and-check (Website) | pass | 80 |
| compatibility (advisory), four cells, including Elixir 1.17 | pass | 499 to 569 |
| phoenix-example (advisory) | pass | 145 |
| deep-quality (advisory) | **fail**, the same dependency audit findings as on #200 | 297 |

Task-scoped containers, volumes and networks (`p199*`) were removed and no `p199` image is left; the 31 build
cache records the local mounted run created were removed one by one. `docker system df` afterwards:

```
TYPE            TOTAL     ACTIVE    SIZE      RECLAIMABLE
Images          252       49        102.1GB   57.09GB (55%)
Containers      59        11        7.643GB   7.095GB (92%)
Local Volumes   211       77        41.96GB   16.62GB (39%)
Build Cache     223       0         25.41GB   16.9GB
```

The one container and volume more than at the start belong to another project. The review catalog on port 4023
and the capture server on 4033 are stopped.

## Screens changed in this phase (for the milestone-end review)

ScrypathOps only (a source checkout, not part of the Hex package). Captures and gaps are under "Rendered review".

| Screen | Changed states |
|---|---|
| Control room | no failures found while the Oban queue is unread |
| Search health | unread queue (verdict, row, retained evidence, row errors); history the key cannot see; long history read in part; unreadable backend story |
| Failed sync | unread queue with no rows; unreadable backend story |
| Sync and index | unread queue in the sync check; promotion blocked because the prepared index is not newer, with the "previous data" sentence; promotion blocked because the queue is unread; "Promotion available, queue not checked" on an unsupported engine |
| Help | zero-downtime reindexing: promote only after the call returns; the unread-queue block and its exception |

## Open items for the release decision

1. **A rendered-review finding blocks an operator task (N15).** Where ScrypathOps cannot read the Oban queue,
   promotion stays disabled and nothing says how to unblock it. Fixing or documenting it is outside the approved
   list and needs a scope yes ([D-42](199-CONTEXT.md)).
2. **Open data hazard.** Promoting during a running reindex can put older data live. Stated in the upgrade
   notes and drift recovery; the screen still says "Ready for promotion" (N14) and Help still says it is blocked
   (N13).
3. **Index-limited API keys (N6).** Shipped documented, no code fix ([D-56](199-CONTEXT.md)).
4. **Preview route incomplete.** Starting the preview deletes three old discarded jobs (backup saved); until
   that is agreed, `npm run ui:review` has not run on the merged code.
5. **`main` is red** on the mounted lane's time budget ([CI ledger](../../reference/CI-EFFICIENCY.md) finding 34).
6. **New advisories** for `mdex` in ScrypathOps development and test dependencies (finding 36). The published
   package's dependencies audit clean.
7. Until the decision, merge nothing to `main`, including the open Dependabot pull requests (#193 to #199): a
   push to `main` rebuilds the release branch and can drop the upgrade notes.

Other recorded, unfixed defects are in [199-FINDINGS.md](199-FINDINGS.md).

## Release decision

**Publish 0.4.0.** On 2026-12-01, in the main session, the maintainer replied with exactly: "publish".

The question asked two separate things:

| Question | Answer |
|---|---|
| Publish 0.4.0, or hold? | **Publish.** |
| May the retained preview be started, which lets the demo's job pruner delete the 3 old discarded jobs? | **Not answered. Still open.** The web service stays stopped and `npm run ui:review` has not run on the merged code. |

No scope yes was given for any finding, N15 included. This plan fixes none of them.

Confirmed before the merge (17:45 UTC): #201 open; head `5bacb9ebe742ca6f4fb652887ddb46491adb65a6`; title
`chore(main): release scrypath 0.4.0`; the six required checks pass on that head; `origin/main` still at
`f43f24917c93bdf2badb32cc2a0ffa0fbf5151d4`, so nothing was merged after #200. The advisory `deep-quality`
check is the one red.

## Published release 0.4.0

#201 was squash-merged at 17:46:09 UTC with `--match-head-commit 5bacb9ebe742ca6f4fb652887ddb46491adb65a6` as
`51fbde348f7ef55a6c9cb9f4a17dc8acd192b33c`. Its tree is identical to the pull request head. The tag
`scrypath-v0.4.0` points at that commit and the GitHub release was published at 17:46:30 UTC.

### Publish job (Release Please run 46707004076)

| Job or step | Result | Seconds |
|---|---|---|
| `release-please` (job 142855773839) | pass | 23 |
| `publish-hex` (job 142856067805) | **pass** | 292 |
| step: workspace clean | pass | 90 |
| step: release contract gate (`mix verify.package`, 147 tests, 0 failures) | pass | 114 |
| step: Hex dry run | pass | 49 |
| step: publish to Hex (published 17:51:11 UTC) | pass | 5 |
| step: `mix verify.release_publish` | pass (its HexDocs step cannot fail, finding N25) | 16 |
| step: `mix verify.release_parity` | pass | 1 |

Package checksum, the same in the publish log, the Hex API and the smoke's lock file:
`d09af38eccaea36b6bc4ba2edde89a05f8d6d423aa9a08e6b61c03628001f959`. Hex reports docs present and no
retirement.

### Local verification after publish

Run from the main checkout on `gsd/phase-199-close` (`origin/main` at `51fbde34` plus planning records),
Elixir 1.19.0 and OTP 28.5, after `git fetch --tags`.

| Command | Result |
|---|---|
| `mix verify.release_publish 0.4.0` | exit 0 (7 s): Hex lists 0.4.0 and a throwaway consumer compiles against it. Its HexDocs step proves nothing (N25) |
| `mix verify.release_parity 0.4.0` | exit 0: the tag and the Hex tarball agree on `lib/`, `guides/` and `docs/` |
| `curl -fsS https://hexdocs.pm/scrypath/0.4.0/golden-path.html \| grep -c 'Apply index settings'`, as the plan wrote it | **0, exit 1**: hexdocs.pm answers 301 and curl without `-L` reads only the redirect |
| the same with `curl -fsSL` | HTTP 200 at `https://scrypath.hexdocs.pm/0.4.0/golden-path.html`; count 1 (the section heading). The page also holds `apply_settings` and `~> 0.4` |
| control: the same for 0.3.21 | HTTP 200, count 0 |
| control: the same for 9.9.9 | HTTP 404 |
| the two header images the tagged README pins on `raw.githubusercontent.com` | HTTP 200, `image/svg+xml`. The rendered hex.pm package page was not opened |

### Keyed Hex smoke

A fresh task-scoped `p199-meili` container (Meilisearch 1.15.2, production mode, keyed; a request without a
key answered 401; no index before the run), then:

```bash
SMOKE_SCRYPATH=0.4.0 SCRYPATH_MEILISEARCH_URL=http://127.0.0.1:7700 \
  SCRYPATH_MEILISEARCH_API_KEY=ci-only-throwaway-master-key \
  elixir .planning/phases/199-documented-path-works/199-hex-smoke.exs
```

`MIX_INSTALL_DIR` was also set to a new empty directory, so nothing came from an earlier install. Exit 0 in
8 s. Resolved from Hex: scrypath 0.4.0, ecto 3.15.0, ecto_sql 3.15.0, ecto_sqlite3 0.26.0, req 0.7.5. Last
lines of the output:

```
scrypath 0.4.0 installed from Hex
ordered ids: [4, 1, 2]
sync_status: ok
```

The ids are the expected published-only, newest-first order from the golden path read out of the installed
package. No index was left on the server. The container was then removed; no `p199` container, volume,
network or image exists. `docker system df` afterwards:

```
TYPE            TOTAL     ACTIVE    SIZE      RECLAIMABLE
Images          252       49        102.1GB   57.09GB (55%)
Containers      59        11        7.64GB    7.095GB (92%)
Local Volumes   211       77        41.96GB   16.62GB (39%)
Build Cache     223       0         25.41GB   16.9GB
```

What this does not show: one operating system and Elixir version, SQLite in place of Postgres, one
Meilisearch version, and only the golden path calls. The walk by a fresh consumer is Phase 200.

## Main after the release merge

All three workflows on `51fbde34` passed.

| Run | Result | Seconds |
|---|---|---|
| CI 46707004258 (17:46:13 to 18:08:23 UTC) | **success** | wall 1330 |
| core (required) | pass | 558 |
| package (required) | pass | 189 |
| repository-contracts (required) | pass | 604 |
| backend (required) | pass | 106 |
| ecommerce-mounted (required), job 142856001617 | pass | **1307** (bake 394, proof step 864) |
| ops-ui (path-scoped) | pass | 531 |
| compatibility (advisory), four cells | pass | 488 to 576 |
| phoenix-example (advisory) | pass | 128 |
| deep-quality (advisory) | **fail**, dependency audit only, the same advisory set as on #201 | 249 |
| Website 46707004095 | build, check and deploy passed | 59 and 66 |
| Release Please 46707004076 | passed; published 0.4.0; opened no new release pull request | 23 and 292 |

`ecommerce-mounted` passed this time, but only just: the job and its proof step took the same 1307 s and
864 s as the failed run 46689115805. The verifier itself ran about 806 s here against 863 s there, with a
limit of 840 s. Measurements and the recommended repair (a larger limit for this job only) are in the
[CI ledger](../../reference/CI-EFFICIENCY.md), finding 37. No workflow or budget was changed.

## Open after the release

1. **The preview question is unanswered.** May the retained preview's web service be started, which deletes
   three discarded jobs dated 2026-11-19 (a database dump is saved)? Until then `npm run ui:review` has not
   run on the merged code, and the milestone-end review has no running preview. The preview checkout and
   storybook still serve `f43f2491`, behind `main`. **Answered later on 2026-12-01 (yes); see "UI-REVIEW.md
   route on merged main": the preview and storybook now serve `88f9e4c1`, and the review ran.**
2. **N15 has no scope yes.** Where ScrypathOps cannot read the Oban queue, promotion stays disabled with no
   documented way out. The other findings in [199-FINDINGS.md](199-FINDINGS.md) are also unfixed, including
   the open data hazard of promoting during a running reindex.
3. **The release verification's HexDocs step cannot fail** (N25).
4. **The mounted lane's time limit** (CI ledger finding 37) can turn `main` or a pull request red again.
5. **`deep-quality` stays red**, now also for the `mdex` advisories in ScrypathOps development and test
   dependencies (CI ledger finding 36).
6. The hold on merging to `main` ended with the publish. Dependabot pull requests #193 to #199 were not
   touched.

