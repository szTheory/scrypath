# Phase 200 discuss B: the fixed task list and the grader

2026-12-09. Read-only research; nothing run, no containers. Target is the published 0.4.1 (not the 0.3.21 of the prep note). V = verified by reading a file in this repo, J = judgment, U = unverified.

## 1. Recommendation in one paragraph

Seven tasks, graded **against the final workspace** by one repo-held script that the walker never sees. The walker starts from a **plain generated Phoenix app with Ecto, Postgres and LiveView and no Scrypath**: a `posts` table, plain `create_post/1`, `update_post/2`, `delete_post/1` in `WalkApp.Content`, a seed task, and an empty `/posts` route. Fixed names in that skeleton are the contract the grader calls. The walker gets a fresh Meilisearch per walk (so there is no index-name collision), the master key (to mint a scoped key, as an adopter would), a goal for each task and no API names. The grader writes unguessable canary strings through the walker's own context, then reads Meilisearch directly with the master key, so a stub or a hard-coded answer cannot pass. Fail-closed rule: a task passes only on an explicit positive marker; anything inconclusive exits 70 and never counts as a pass or as a walker failure.

## 2. Task list

The walker's prompt names the outcome, the pinned version (`scrypath 0.4.1`), and the allowed sources. It does not name `Scrypath.*` functions, settings or Mix tasks: finding them is the thing under test. It says "keep going, record what blocked you, and write `WALK-NOTES.md` as you go".

| # | What the walker is told | Observable pass condition | Grader command |
|---|---|---|---|
| T1 | Add search for `posts` with `scrypath ~> 0.4` from Hex. Search matches title and body, filters on `status`, sorts newest first. | `mix.lock` pins `scrypath` 0.4.1 from Hex (no `path:` or `git:`); `mix compile` clean; the live index (read with the master key, `GET /indexes/*/settings`) lists `status` filterable and `inserted_at` sortable. | `grade.sh t1` |
| T2 | The app talks to Meilisearch with a **non-master** key. Save the key value in `walk/api_key.txt`. Read it from the environment in `config/runtime.exs`. | `GET /keys/<value>` (master key) succeeds, the key's `actions` contain no `*`, it is not the master key; the app config holds no literal key (literal found = recorded nit, not a fail). Real use is proved by T3 running with this key. | `grade.sh t2` |
| T3 | Posts created, updated and deleted through `Content` appear, change and vanish in search. `Content.search_posts(q, opts)` returns `{:ok, result}` with `result.records`. | See section 3: canary create, update, delete, each read raw from Meilisearch; `search_posts` with a filter and a sort returns the expected ids in the expected order. Mode-agnostic: waits by polling, up to 60 s. | `grade.sh t3` |
| T4 | Writes must not block the web request: move indexing to Oban. | `oban_jobs` gains a row whose worker name contains `Scrypath` during a grader `create_post`; Oban is supervised with a queue the row's queue names; the canary becomes searchable within 60 s; the request-path call returns before it does (the grader reads the Meilisearch document right after return and records "not yet indexed" as supporting evidence only, since it is timing). | `grade.sh t4` |
| T5 | Write tests that pass **with Meilisearch stopped**: at least create, update, delete and search. | Grader runs `docker stop` on the walk's Meilisearch, then `mix test` in a clean copy: exit 0, at least 4 tests, 0 skipped or excluded, and the telemetry canary (section 3) saw at least one `[:scrypath, :sync, :upsert]` and one `[:scrypath, :search]` span. Meilisearch is restarted afterwards. | `grade.sh t5` |
| T6 | `/posts` is a LiveView: search box, 5 results per page, working next and previous links, total count shown, URL carries `q` and `page`. | Grader seeds 12 published and 3 draft posts sharing a token. `live(conn, "/posts?q=<token>&page=1")` shows 5 titles; `page=3` shows 2; `page=4` shows none; no draft title appears; the text "12" appears; an `a[href*="page=2"]` exists on page 1 and clicking it renders page 2. | `grade.sh t6` |
| T7 | "After a deploy, one post is missing from search and one sync failed. Use the docs to find the failed work, say why, and make the post searchable." Run `walk-incident` first. Record the failed task id, its cause and the commands you ran in `RECOVERY.md`. | The incident script (provided outside the workspace) inserts a canary row straight into Postgres (drift) and submits one raw document with an invalid id to the index (a failed task); it writes both to a grader-only file. Pass: canary found by `Content.search_posts`; `RECOVERY.md` contains the planted task uid; both required. Precedent for the plant: `seed_older_failure!/1` in `test/scrypath/live_operator_verification_test.exs` (V). | `grade.sh t7` |

Not probed: highlight, crop, deep paging, facets, multi-index, multitenancy (FLOW-02). T5's expected outcome is a documentation gap, not a bug: no 0.4.1 guide teaches `req_options` or `Req.Test` (V: `grep` finds no `req_options` in any guide, and `Req.Test` only as a passing remark about library-internal tests in the faceted guide; Phase 201 writes the testing guide). A fail there is the baseline the Phase 201 rerun is measured against. State that in the walk protocol so nobody tunes the task to pass.

Task order is T1 to T7 in one session, with a `git tag walk-tN` after each (timeline and per-task time only; grading uses the final tree). If an earlier task is left broken, later tasks fail with a cascade note, not a fresh finding: the grader prints `blocked-by` for T3 onward when T1 or T2 fail, and the record counts cascades once.

## 3. Skeleton given to the walker

Over-scaffolding hides gaps (a pre-wired `use Scrypath` hides the schema docs); under-scaffolding burns the budget on `mix phx.new` and Postgres (J, and Phoenix setup is not what Phase 200 measures).

- **Given:** a `mix phx.new walk_app --no-mailer --no-dashboard --no-gettext` tree, deps fetched and compiled, `mix test` green with zero search code. Migration and plain `WalkApp.Blog.Post` (`title`, `body`, `status` strings, `timestamps()`). `WalkApp.Content` with `create_post/1`, `update_post/2`, `delete_post/1`, `list_posts/0` as plain `Repo` calls. A seed mix task (20 posts). `router.ex` has no `/posts` line (T6 is theirs). Postgres and a fresh keyed Meilisearch (`getmeili/meilisearch:v1.15` by digest, production mode, master key in `WALK_MEILI_MASTER_KEY`), URL in `SCRYPATH_MEILISEARCH_URL`. `oban` is not in `mix.exs`.
- **Not given:** any Scrypath code, the scoped key, a test stub helper, the Oban setup, the LiveView, a repo checkout, a network route to GitHub.
- **Fixed contract names:** only the four `Content` functions, the `/posts` route with `q` and `page` params, and the two walker deliverables `walk/api_key.txt` and `RECOVERY.md`. The grader calls nothing else, so the walker's internals stay free.
- **Freeze:** commit the skeleton tree hash and the image digest in the protocol. Rebuild only on purpose.

## 4. Grader structure

One bash script `grade.sh` (sub-commands `t1` to `t7`, `all`, `transcript`, `selftest`) plus small `.exs` files for the parts that need the walker's code (`mix run`). No dependency beyond `curl`, `jq`-free parsing in Elixir (`Jason` is already in a Phoenix app), `docker`, `psql`. It lives in the repo under the Phase 200 directory and is **copied into the workspace copy only after the walker's session has ended**.

How each check reads the world:
- The grader works in a **copy** of the final workspace, so grading cannot change the evidence, and it resets the DB (`ecto.reset`-like, via its own script) before each task.
- Writes go through the walker's `Content` under `MIX_ENV=dev`, `mix run grade/tN.exs`. Reads for T1 to T4 and T7 go to Meilisearch **directly** with the master key (`GET /indexes/<uid>/documents/<id>`, `GET /tasks`), not through the walker's search. The one run through the walker's search is the filter-and-sort result.
- Canaries are fresh random words per grading run (`gradeXXXXXXXX`), so hard-coded or cached output cannot match. Sort proof copies the Phase 199 pattern (V, `guide_path_live_test.exs`): identical text, differing `inserted_at`, expected order neither ascending nor descending by id.
- Waiting: poll `GET /tasks?indexUids=<uid>&statuses=enqueued,processing` until empty (30 s cap, 60 s with Oban), never `sleep N`.
- The index uid is discovered from `GET /indexes` on the walk's own Meilisearch, which holds only the walker's indexes. Exactly one index with posts documents is expected; zero or several exits 70, not a guess.
- T5 telemetry canary: `elixir -r grade/attach_telemetry.exs -S mix test` attaches a handler to the documented spans (V: `guides/telemetry.md`) and prints counts at exit. A suite that mocks above Scrypath (its own fake module) reports zero and fails T5. This is the best cheap check; it cannot judge whether the stub's canned answers are circular.
- Transcript scan (`grade.sh transcript <file>`): **allowlist, not denylist**. Every fetched URL host must be in `hexdocs.pm`, `hex.pm`, `meilisearch.com`, `docs.meilisearch.com`, `elixir-lang.org`, `phoenixframework.org`, `hexdocs.pm` packages of the app's own deps. Any `Read`, `grep`, `cat` or `ls` argument under `deps/scrypath` or `_build/*/lib/scrypath`, any `github.com` URL, and any search-result hit on the repo is a **PEEK**. Peeks are flagged, not failed (the protocol logs them as "docs insufficient" and marks the task assisted). An unparseable or missing transcript exits 70. Enforcement is better done at the container (no route to GitHub); the scan is the second layer.

Exit-code map, per task and for `all`:

| Code | Meaning |
|---|---|
| 0 | PASS: the explicit positive marker printed |
| 1 | FAIL: the check ran and the condition was false |
| 2 | NOT ATTEMPTED: the deliverable (file, route, dependency) is absent |
| 3 | BLOCKED: an earlier task this one depends on failed (cascade) |
| 20 | PEEK: pass or fail stands, but the transcript scan found a forbidden read (reported beside the code) |
| 70 | INSTRUMENT ERROR: service down, timeout, unparseable output, ambiguous index; says nothing about the walker; the walk record marks the task "ungraded" until fixed |

`all` prints a JSON line per task and exits with the worst non-70 code only if no 70 occurred. Fail-closed means: a wrapper `trap` turns any unexpected shell error into 70, `set -euo pipefail` is on, and "PASS" is only ever printed by the last statement of a check that has just seen its marker.

## 5. Anti-gaming and honesty limits

- The walker cannot read the grader or the incident's planted file (outside the workspace, root-owned 0600) and never sees the canaries.
- A stubbed `Content` fails T3 and T7 because Meilisearch is read directly. Stubbing Meilisearch itself would need the master key; the master key is in the walker's environment for minting the key (the adopter-realistic step), so T3 also asserts the document exists on the real server and T1 asserts real settings. A walker that fakes a server at the same URL is out of scope; the transcript would show it.
- T5 can still be passed by a circular stub. Record a nonblocking, scoped reading of the test file: "tests assert behavior through Scrypath, not only the stub's own return value". It is a human or model read of one file and is labelled as not independent.
- A pass is weak evidence (friendly reader, same model family as the authors); a fail is useful. Label stays "maintainer-side friction evidence".

## 6. Instrument validation before the first walk

1. **Reference solution.** Written by a fresh agent (not the walker, not the grader author) who follows only HexDocs 0.4.1 plus Phoenix, Oban and Meilisearch docs, in the same container, with the same transcript scan. Where it needs source knowledge (T5 almost certainly needs `req_options` and `Req.Test`), it writes `NEEDS-SOURCE.md` naming each gap. The solution lives under the Phase 200 grader directory in the repo, never in the container image or any path the walker reaches. It proves the grader is satisfiable; it is not a statement that docs suffice, and the NEEDS-SOURCE list is a free preview of the walk's findings (record it, do not fix docs before the walk).
2. **Planted failures (mutants).** `grade.sh selftest` runs the reference and then one mutant per row and asserts the expected exit code:

| Mutant | Must fail |
|---|---|
| Skeleton untouched | T1 to T7 all exit 2 or 3 |
| `path:` dependency in `mix.exs` | T1 |
| Settings step removed (no `apply_settings`) | T1 and T3 sort/filter |
| `sortable:` or `filterable:` left out of `fields:` | T3 |
| Master key put in `walk/api_key.txt` | T2 |
| `delete_post` leaves the document | T3 delete |
| Update does not re-sync | T3 update |
| Content returns hard-coded hits | T3 and T7 |
| Inline mode left on (no Oban dependency) | T4 |
| Oban added but jobs inserted in `testing: :inline` style (no row) | T4 |
| Test suite that calls Meilisearch | T5 (container stopped) |
| Test suite that never calls Scrypath | T5 (telemetry canary) |
| Pager shows 6 per page; draft not filtered; no page links | T6, three mutants |
| Failed task ignored (canary never made searchable) | T7 |
| `RECOVERY.md` with wrong uid | T7 |

3. **Idempotence and flake check.** Run `grade.sh all` three times on the reference in a row on the same containers: identical results, no stale canaries, no leaked indexes. A check that flips once is fixed or demoted to evidence, not retried until green.
4. **Scanner self-test.** Feed `transcript` a synthetic file with one planted GitHub fetch, one `deps/scrypath` read and one clean file: expected PEEK, PEEK, clean; plus a truncated file: 70.

## 7. Cheap consistency checks before expensive walks

Run in this order, each before the next (AGENTS cheap-first rule):
1. `bash -n grade.sh`; `shellcheck` if installed (not required).
2. Pin check: `mix hex.info scrypath` shows 0.4.1; `curl -fsSL https://hexdocs.pm/scrypath/0.4.1/` is 200 (same probe Phase 199.1 uses, V); image digest equals the protocol.
3. Skeleton: `mix deps.get && mix test` green with no Scrypath; tree hash equals the recorded one.
4. Prompt lint: the walker prompt contains no `Scrypath.` identifier, no `highlight`, `crop`, `FakeBackend`, `mix verify`, repo URL or file path (a `grep` list).
5. Meilisearch fixture: unauthenticated request returns 401, master key returns 200, `docker ps --filter name=p200` shows one container per walk, task-scoped names, removed at the end (AGENTS Docker cleanup rule).
6. `selftest` matrix, then the reference once, then the three-run flake check. Only then the first walk.

## 8. Patterns, footguns, adversarial pass

Patterns kept: per-walk container (no naming collision), canaries, raw read-back, poll-not-sleep, exit code per task, mutants for the grader. Footguns: Meilisearch tasks are asynchronous, so any "write then read" without a task poll is a flaky check; Oban `testing: :manual` versus dev queues change what a `mix run` grader sees (the grader runs `MIX_ENV=dev`, and a walker whose Oban queue is only configured for another env fails T4 correctly); `mix test` in `MIX_ENV=test` loads the walker's own stubs, which is why the live checks do not use it; a stopped container on a shared host must be restarted by a `trap`; concurrent walks need distinct ports and container names; an `ecto.reset` in the grader copy must never touch the walker's database name.

Adversarial challenges to this recommendation:
- *"Final-state grading hides inline-before-Oban progress."* True; T3 is mode-agnostic by design and tags give the timeline. Cost of per-tag grading is a DB and container reset per tag, not earned for a first walk.
- *"Giving the master key lets the walker cheat."* It is the adopter's real position (the docs say use a scoped key, not how to mint one: V, `meilisearch-operations.md`), so withholding it would create a fake gap. The raw read-back and the transcript make cheating visible.
- *"The grader is a second product to maintain."* Keep it under 400 lines, in the phase directory, deleted or archived with the walk; the same instrument serves the Phase 201 rerun, which is its second use.
- *"7 tasks in one budget."* The risk is a stall on T1 starving the rest. Mitigation: a per-task time box in the protocol (stated, with a standard hint-free skip: "move on, record the blocker"), which turns a stall into a cascade note.
- *"The incident plant (raw invalid id) is unlike a real failure."* It is the only deterministic, version-independent, timing-free failed task, and the 199 live tests already rely on it. An Oban discarded-job plant would couple the grader to worker arg shapes and to retry timing; revisit if a later release changes how failed work is classified.

## 9. Confidence and what would change it

Seven tasks and final-state grading: 0.8. Skeleton scope (plain Phoenix, Content contract, nothing from Scrypath): 0.75. T5 grade design (offline pass plus telemetry canary, circularity accepted): 0.65. T7 plant: 0.7. Transcript allowlist as a PEEK flag rather than a fail: 0.7.

Would change it: the reference run needs more than one `NEEDS-SOURCE` item outside T5 (then the docs, not the grader, are the first finding and Phase 201 scope grows, to be handed to the maintainer); mutants that cannot be made to fail a check (the check is cut, not softened); the walk harness cannot restrict network egress (then the scan becomes the only layer and the peek count is reported as a lower bound); a second independent walk disagreeing on a task's pass (a flaky or ambiguous check, fix at the cause).

## 10. Risks

Flaky live smoke (mitigated: polling, canaries, three-run check); self-grading blindness (the same model family wrote docs and walks, a limit stated on every result); cost of three Phoenix containers per walk (reuse one Postgres, one Meilisearch per walk); `docker stop` behaviour under Docker Desktop (a `trap` restart plus the INSTRUMENT ERROR code); home paths in recorded output (strip `~` before saving, per AGENTS).
