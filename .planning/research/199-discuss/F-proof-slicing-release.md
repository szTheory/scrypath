# 199-F: proof, plan and PR slicing, release (PATH-01, FLOW-01 to FLOW-03, release point 1)

2026-11-30. Researched on `gsd/phase-199-documented-path-works` (equal to `origin/main`).

## 1. Recommendation

**Three plans, one squash PR. Each plan commits its failing test first and records the red run in the phase directory.
The guides are tested by extracting their own fences and running them against a keyed server. Release notes use a
`BEGIN_COMMIT_OVERRIDE` block, one `fix:` line per adopter-visible change; upgrade notes go in a guide section (in the
PR) and a hand commit on the release PR.** Confidence 0.85. What would change it: plan 199-01 green while 199-02 or
199-03 waits more than a day on a maintainer decision (split and ship the green part); area A or E choosing a design
that makes the plans overlap more (then run them serially).

## 2. Decisions

F-01 **Red evidence.** Inside each plan, task 1 is a test-only commit (`test(199-0N): <defect> fails on current
code`), formatted and compiling, in which only the new tests fail, on an assertion about adopter-visible behavior (not
a missing module or struct key where that can be avoided). `199-REPRO.md` gets one row per defect: requirement, test
file and name, base SHA, red SHA, exact command, exit status, trimmed failing assertion (no absolute paths), verdict,
fix SHA, green command. After the PR exists, add its number: `git fetch origin refs/pull/<n>/head` keeps the red
commits fetchable after the squash and branch deletion.
- Never rebase, amend or force-push once a red SHA is recorded. Meet "branch up to date" with `gh pr update-branch` (a
  merge commit on the branch is fine, the squash drops it). Merge executor worktrees into the phase branch; do not
  cherry-pick or rebase them.
- Do not push a red head to see it fail on hosted CI.
- Fallback replay that needs only `main`: temporary worktree at `<squash>^`, check out the new test files from
  `<squash>`, run them, expect non-zero. Not a CI gate.

F-02 **Not reproduced.** Row verdict `not reproduced`, with base SHA, command and passing output. Keep the passing
test on `main` if it runs in about a second and asserts something an adopter sees; otherwise paste its source into
`199-REPRO.md`. No fix, no changelog line, and note the drop in the REQUIREMENTS traceability row.

F-03 **Never on `main`:** `@tag :skip`, a new exclude tag, a "known failure" list, `continue-on-error`, a widened
assertion, or an integration file that no curated list runs (F-05).

F-04 **Where tests live.**

| Proof | File (new unless noted) | Required lane |
|---|---|---|
| PATH-02 live: three guides, plus planted failures | `test/scrypath/guide_path_live_test.exs`, `:integration` | backend (keyed) |
| PATH-02 offline: fences compile with zero diagnostics; filterable and sortable are in `fields`; a settings fence exists and waits | `test/release/guide_path_contract_test.exs`, untagged, planted in-memory cases | core |
| PATH-03 payload, explicit override, reversed-order drift | existing settings and drift unit files | core |
| PATH-03 live: two sortables, reversed stop words | in the guide live file or `live_meilisearch_verification_test.exs` | backend |
| PATH-04 inspector on SQLite Oban (`Oban.Engines.Lite`) | `test/scrypath/oban/` | core |
| PATH-04 same query on Postgres (area C decides) | new `:postgres` file, added to `@postgres_tests` | backend |
| PATH-05 fake client, 1,200 + 1, planted empty-partial case | `test/scrypath/operator/` | core |
| PATH-05 live, real 1,200 + 1 (1.3 s to build) | `live_operator_verification_test.exs` | backend |
| PATH-06 leads | server semantics live (second reindex, promotion); the rest unit | backend or core |
| Guide sentence pins | `test/scrypath/docs_contract_test.exs` (existing) | package only |

Nothing goes in `phoenix-example` (advisory, server has no master key) or `coverage`.

F-05 **Curated lists.** `mix verify.backend` runs only the files named in `@integration_tests`
(`dev/mix/tasks/verify.meilisearch_smoke.ex`) and `@postgres_tests` (`verify.postgres.ex`). Add one cheap core test:
every `test/**` file tagged `:integration` or `:postgres` is in a list or in an allowlist with a reason
(`ops_dependency_boundary_test.exs` runs through `verify.ops_ui`; `verify_release_parity_test.exs:106` is found by no
list). Plant a missing entry.

F-06 **One extraction helper**, `test/support/guides.ex` (`Scrypath.TestSupport.Guides`), reused by Phase 201:
`fence!(path, needle)` returns exactly one Elixir fence or raises naming path and needle (built on
`SnippetParity.fences/1`); `compile!(source, rename)` returns modules and `Code.with_diagnostics` output. No markdown
markers: golden path's first schema and config fences already carry the README parity marker slot. No copied snippet
plus drift guard.

F-07 **Guide live contract.** Extract config, schema, settings-step, context and filtered-search fences from each of
the three guides and evaluate them verbatim. Allowed harness, closed list, stated in the test: rename the top
namespace `MyApp` per guide; define `Repo` and the `posts` table; set the env vars the config fence reads; add
`:index_prefix` (prefix `scrypath-guide-<os time>`). Nothing else: no API key, URL or `changeset/2` injected. Assert
**ordered ids**, not `{:ok, _}`. Seed documents with equal relevance and distinct `inserted_at` so the expected order
differs from id order (for example `[2,1,3]`), include one non-published row. Planted cases call the same runner on
mutated source and first assert the mutation changed it: settings step removed (expect 400 `invalid_search_filter`);
`:status` dropped from `fields` (expect zero hits, no error); `:inserted_at` dropped (expect wrong order, no error).
Run all three guides live (about 1 s each), so no sibling drift guard is needed. Area A must make the fences runnable:
the config fence reads the API key, the schema or context fence defines `changeset/2` and `update_post/2`, and the
search fence asks for page 1 (see section 4).

F-08 **Three plans, cap respected.**
- `199-01` documented path (PATH-02, PATH-03): `settings.ex`, drift and reindex verification, three guides, README
  parity, helper, guide tests, list guard, keyed root compose (F-13). If area A's settings step is `reindex`, the
  fresh-install and second-reindex fixes move into this plan.
- `199-02` operator truth (PATH-04, PATH-05) as **one** plan: both edit `operator/status.ex`, `failed_work/*`,
  `reconcile.ex` and their structs. Owns the sync-modes and operator guides.
- `199-03` leads and close (PATH-06): `reindex.ex` and `reconcile.ex` overlap 01 and 02, so wave 2. Also owns
  `199-FINDINGS.md`, release notes, `.planning/PROJECT.md` if claims change, full local mirror, PR.

Wave 1 is 01 and 02 in parallel worktrees (shared file: the smoke list only). Each executor needs its own Meilisearch
(or a distinct explicit prefix; `System.unique_integer` is per VM and can collide on a shared server) and its own
`MIX_TEST_PARTITION` (`verify.postgres` drops the database). Long lanes run once, on the integrated head.

F-09 **One PR**, title `fix: make the documented search path work and report sync state truthfully`. Squash message is
the PR body (repo setting), so end the body with:

```
BEGIN_COMMIT_OVERRIDE
fix(docs): the filtered, sorted search in the golden path and sibling guides works as written
fix(settings): send declared sortable attributes to Meilisearch; compare sortable attributes and stop words as sets
fix(operator): read Oban jobs in :oban mode, or report the queue as not observed
fix(operator): status, failed-work and reconcile calls work past 1,000 tasks and mark partial history
END_COMMIT_OVERRIDE
```

Add one line per reproduced and fixed lead; delete any dropped defect. No `!` or `BREAKING CHANGE` (that changes the
version). Write the lines in adopter words; each becomes a 0.3.22 bullet. Land the final verification record in a
planning-only follow-up PR rather than rerunning the library lanes.

F-10 **Upgrade notes, two places.** (a) In the fix PR: an "Upgrading from 0.3.21 or earlier" section in the owning
guide (precedent `guides/sync-modes-and-visibility.md:146`): sortable applies at the next settings apply or reindex;
explicit `settings:` wins; drift output may change; `:oban` users may newly see failed work; history can be partial;
changed reindex behavior. (b) Draft `### Upgrade notes` in `199-RELEASE-NOTES.md`, then commit it to the release PR's
`CHANGELOG.md` from a human account (done for 0.3.18 to 0.3.21). That push also starts the bot PR's CI. Do it after
every other merge: another push to `main` can rebuild the release branch and drop the edit.

F-11 **Guides may land with the code.** HexDocs changes only on publish; the website build reads `mix.exs` and its own
pages, not guides; CONTRIBUTING already says `main` may contain unreleased changes. Keep `{:scrypath, "~> 0.3"}`.
Writing `~> 0.3.22` before the release fails the install-line guard; if the guide needs the new behavior, say "0.3.22
or later" in prose.

F-12 **Pre-push, cheapest first, on the committed head** (record any skip in `199-VERIFICATION.md`): `mix format
--check-formatted`; changed tests; docs and release text contracts (3 s); operator, Oban, Meilisearch units (12 s);
`mix verify.no_optional_deps` (9 s, critical after the Oban inspector); keyed `mix verify.backend` (F-13);
`MIX_ENV=test mix dialyzer` (about 35 s warm); `scripts/ci/pre_push.sh` (about 60 s); `mix verify.package` (the only
lane with the docs contract); `mix verify.core --exclude integration --exclude docs_contract` (about 6 min); `mix
verify.repository_contracts` (about 6 min); `mix verify.ops_ui` (6 to 8 min; `lib/` changes trigger the hosted lane
and ops screens read these calls); `mix verify.ecommerce_mounted` once on the final head, because mounted failed-sync
triage reads changed `lib/` code. Planned skips with reason: the Node half of repository-contracts (no `scripts/ci` or
example file changes; revisit if one does) and the Elixir 1.17 compatibility cells (not available locally).

F-13 **Keyed local mirror.** Root `compose.yaml` starts Meilisearch with no master key, so the ledger's local backend
mirror no longer matches CI. Set `MEILI_ENV: production` and the throwaway `MEILI_MASTER_KEY:
ci-only-throwaway-master-key` there; update CONTRIBUTING and ledger row `backend`: `docker compose -p p199 up -d
--wait postgres meilisearch`, then `SCRYPATH_INTEGRATION=1 SCRYPATH_MEILISEARCH_URL=http://127.0.0.1:7700
SCRYPATH_MEILISEARCH_API_KEY=ci-only-throwaway-master-key
SCRYPATH_POSTGRES_URL=postgres://postgres:postgres@127.0.0.1:5434 mix verify.backend`, then `docker compose -p p199
down -v` and `docker system df`.

F-14 **Release point 1** (`199-RELEASE.md`, each step with output):
1. Fix PR squash-merged on green exact head; planning follow-up merged; `main` green.
2. Release PR says 0.3.22 in `mix.exs`, manifest and CHANGELOG.
3. Push upgrade notes to its branch; required checks green on that head (about 14 to 19 min).
4. **Stop. Ask the maintainer.** No merge without an explicit yes.
5. Merge; the publish job runs `verify.release_publish` and `verify.release_parity`. Rerun both locally with `0.3.22`
   (fetch tags first) and record.
6. Keyed smoke from Hex: a throwaway `Mix.install` script in the phase directory pinned `{:scrypath, "== 0.3.22"}`
   plus the SQLite adapter, reading `guides/golden-path.md` **from the installed package**, run against a task-scoped
   production-mode keyed Meilisearch 1.15; assert the ordered ids and one `sync_status`. `release_publish` only
   compiles a schema, so it cannot show this.
7. `curl` the versioned HexDocs golden-path page and find the settings step. Remove containers.

F-15 **Phase directory** `.planning/phases/199-documented-path-works/`: `199-CONTEXT.md`, `199-VALIDATION.md` (each
success criterion mapped to a command and exit code), `199-0N-PLAN.md` and `-SUMMARY.md`, `199-REPRO.md`,
`199-FINDINGS.md` (all five leads plus unlisted defects: result, fix or handoff), `199-VERIFICATION.md` (`status:
passed`, lanes run and skipped, hosted run id on the exact head), `199-RELEASE-NOTES.md`, `199-RELEASE.md`, the smoke
script. No UAT file, no `human_needed`, none of the markers `no_human_gates_contract_test.exs` rejects. The release
stop is a decision, recorded as one.

## 3. Options weighed

| Point | Chosen | Rejected, and why |
|---|---|---|
| Red evidence | Branch commits, recorded output, PR ref | Output only: not replayable. Hosted red push: about 16 min and money. Skipped red tests on `main`: forbidden |
| Guide contract | Extract and run | Copy plus drift guard: second source, and today's defects are exactly compile and runtime failures a text guard misses |
| PR count | One | Two or three: each adds about 16 min wall and about 80 runner-minutes and, with strict up-to-date, serializes. Cost: a larger review and all-or-nothing revert |
| Plans | Three | Separate reproduce-all plan: extra plan and a red branch between plans. Five (one per defect): file overlap |
| Upgrade notes | Guide section plus release-PR commit | Commit body only: Release Please writes bullets, not an upgrade section |

## 4. Evidence

- RAN `mix test` on the six docs, README, snippet, install-line, shipped-docs and forbidden-phrase files: 180 tests, 0
  failures, 3.0 s. Operator, Oban, Meilisearch, reindex units: 305, 0 failures, 12.3 s. `mix verify.no_optional_deps`:
  pass, 8.7 s. Load average 9 to 13.
- RAN the four live files through a scratch runner (prefix changed to `p199f-`) against the keyed server: 9 tests, 0
  failures, 10 s. This was not the `mix verify.backend` task; Postgres not run.
- RAN scratch script over `golden-path.md` fences, keyed server: config as written gives 401
  `missing_authorization_header`; `publish_post/2` raises (`Post.changeset/2` undefined, compile warning only); with a
  key and no settings step, search gives 400 `invalid_search_filter`; with settings but guide `fields`, zero hits;
  with fields and an explicit sortable override, one hit on page 1 and **zero on page 2**, which is the page the guide
  asks for.
- RAN `with_diagnostics` over the guides: `getting-started.md` and `phoenix-walkthrough.md` context fences **do not
  compile** (`undefined function update_post/2`).
- RAN planted order case: sort field in `fields` gives `[2,1,3]`; left out gives `[1,2,3]`, no error.
- RAN `Scrypath.reindex/2` live: ignores `config :scrypath, :defaults` (raises `meilisearch_url is required`; used
  default prefix `scrypath`). With the URL passed and **no live index**, the swap task fails `index_not_found`, the
  `__reindex` index stays, and every retry fails `index_already_exists`. With a live index, the first reindex succeeds
  and the **second fails** at `indexCreation`. (The stray `scrypath_post__reindex` my run made was deleted.)
- CODE `lib/scrypath/options.ex:415-420` and `lib/scrypath/backfill.ex:30` (no `Config.resolve!`).
- RAN 1,200 succeeded plus one failed task, live: enqueue 1.2 s, drain 0.1 s.
- RAN `git ls-remote origin refs/pull/123/head refs/pull/189/head`: both resolve. `gh api`: squash only, title
  `PR_TITLE`, message `PR_BODY`, linear history, strict, six required contexts.
- CODE `dev/mix/tasks/verify.meilisearch_smoke.ex:24-29`, `verify.postgres.ex:30-32`, `.github/workflows/ci.yml:98`
  (core excludes integration and docs contract), `:255-260` (keyed), `:408-410` (example unkeyed), `compose.yaml`
  (unkeyed), `verify.release_publish.ex:150-170`.
- CODE `CHANGELOG.md` 0.3.18 and the body of commit `b67c964`: one squash, seven override lines, seven bullets. `git
  log`: hand commits on release branches (`6fd792a4`, `6c31ca15`, `9b7ccb91`).
- CODE `.planning/reference/CI-EFFICIENCY.md` findings 21, 22, 28 and the Release timings (hosted numbers quoted, not
  re-measured).
- DOC https://github.com/googleapis/release-please/blob/main/README.md (multiple changes per commit, commit override,
  squash recommended; silent on keeping hand edits, ledger is the local evidence).
- Not run: `verify.core`, `package`, `repository_contracts`, `ops_ui`, `ecommerce_mounted`, `dialyzer`, the Postgres
  suite, the Hex smoke script, `Code.with_diagnostics` inside `mix test` under `--warnings-as-errors`.

## 5. Footguns for the planner

- A new `:integration` file passes everywhere while running nowhere (F-05).
- `docs_contract_test.exs` is excluded from `core`. Pins to watch: golden path list from `:533` and `:634`; `field
  :status, :string` in README and golden path (`:526`); getting-started sentences at `:665`; walkthrough numbered
  headings 1 to 4 at `:700` (a new numbered settings heading breaks them; use a subsection or update the pins in the
  same commit); `:1269`.
- README schema and config fences must equal the golden path's, or carry the reasoned marker directly above the fence.
  README caps: 800 words, 60 fenced lines. A new `meilisearch_api_key:` line or `fields:` change lands in both.
- Fence needles must be unique: golden path calls `Scrypath.search(` in two fences.
- Warnings are the only signal for the missing `changeset/2`; assert zero diagnostics.
- A `sort` check proves nothing when relevance differs or when seed order equals sorted order.
- Do not plant "no task wait": it is a race. Check the wait statically.
- Further tests pin the golden path's CI paragraph (`phoenix-example`, `pull requests`, smoke script order).
- `verify.core` and the nested contract tests need a committed tree.

## 6. Adversarial pass

- "PR refs are a GitHub detail." True; hence the recorded output and the replay from `main`.
- "One PR hides which fix broke something." Per-plan commits stay on the PR ref; split trigger in 1.
- "Renaming `MyApp` is not as written." It is one declared substitution; the alternative is one VM per guide. If the
  maintainer's reading is literal, run golden path unrenamed in its own file.
- "Running three guides triples brittleness." Each failure is something an adopter would hit.
- "Keying root compose surprises a contributor." Test-only file, not packaged, throwaway key, and it restores what a
  local run proves. Dropping F-13 costs only a `docker run` line in the ledger.
- "A mounted-lane local run does not earn its cost" (finding 22). Once, on the final head; a load-induced timeout is
  recorded as a skip, not retried repeatedly.

## 7. Needs the maintainer

Nothing from this area before planning. Release point 1 needs the explicit yes. For areas A and E: the reindex and
guide defects in section 4 are beyond the prep notes and may grow plan 199-01.

## 8. Canonical refs

`.github/workflows/ci.yml`, `.github/workflows/release-please.yml`, `dev/mix/tasks/verify/capability.ex`,
`dev/mix/tasks/verify.meilisearch_smoke.ex`, `dev/mix/tasks/verify.postgres.ex`,
`dev/mix/tasks/verify.release_publish.ex`, `test/support/release/snippet_parity.ex`,
`test/support/meilisearch_integration.ex`, `test/scrypath/docs_contract_test.exs`,
`test/scrypath/readme_contract_test.exs`, `test/release/install_line_contract_test.exs`,
`test/scrypath/no_human_gates_contract_test.exs`, `guides/golden-path.md`, `guides/getting-started.md`,
`guides/phoenix-walkthrough.md`, `docs/releasing.md`, `CONTRIBUTING.md`, `compose.yaml`,
`.planning/reference/CI-EFFICIENCY.md`, `.planning/reference/CLAIM-OWNER-MAP.md`
