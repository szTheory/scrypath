# Phase 201 release record (release point 2, 0.4.2)

## Req floor

mix.exs requires `{:req, "~> 0.6.1 or ~> 0.7"}`, so the guide may promise only what both ends of that range have.

- Req 0.6.1: the Req.Test page at hexdocs.pm/req/0.6.1/Req.Test.html was fetched on 2026-12-09 and lists `stub/2`, `json/2`, `allow/3` and `raw_body/1`. The guide's stub uses `Req.Test.json/2` and `Req.Test.raw_body/1`, and the guide names `Req.Test.stub/2` and `Req.Test.allow/3`; all four are documented there. No 0.6.1 code was run (only the locked version can be run in this repository).
- Req 0.7.5 (the locked version): the guide's fences compile and run offline through `test/release/testing_guide_run_test.exs`, which exercises `stub/2`, `json/2` and `raw_body/1`; `allow/3` is named in the guide's text for spawned processes and is not run.
- What the guide may promise: `req_options` with `plug:` and `retry:` only. It promises nothing about Req internals.

## Earlier release

release point 1 (0.4.0): .planning/phases/199-documented-path-works/199-RELEASE.md

## Milestone plan count

Plan count: 199: 5, 199.1: 2, 200: 1, 201: 2; about 10 against the about 8 accepted (D-19). Reported only; no plan was added.

## Pre-push lanes

Local mirror of each required lane on the committed code head, cheapest first, one machine at load 10 to 14. The code head is `9c58626f95afceace1a0c7ee0880efd2e8bc287d`; the records committed after it touch only `.planning/` paths (checked by the lanes guard in Plan 201-01 Task 4).

| Order | Lane or check | Command | Result | Seconds |
| --- | --- | --- | --- | --- |
| 1 | format | `mix format --check-formatted` | pass | 1 |
| 2 | the three new test files | `mix test` on `testing_guide_run_test`, `testing_guide_contract_test`, `walk_doc_fixes_contract_test` | pass (run on the previous head, rerun inside row 3) | 7 |
| 3 | release tests | `mix test test/release` | pass, 246 tests, 3 excluded (previous head) | 72 |
| 4 | docs contract (package lane file) | `mix test test/scrypath/docs_contract_test.exs` | pass, 81 tests | 2 |
| 5 | docs build and sentinels | `mix docs --warnings-as-errors`, then the sentinel check over `201-SENTINELS.md` | pass; 16 phrases, each in its built page, absent from the same source at `scrypath-v0.4.1`, copied into a contract test | 2 |
| 6 | no optional deps | `mix verify.no_optional_deps` | pass | 1 |
| 7 | compile | `mix compile --warnings-as-errors --force` | pass | 1 |
| 8 | backend, keyed with Postgres | `mix verify.backend` against a Meilisearch v1.15 container in production mode with a master key and a Postgres 16 container (task-scoped names `p201-*`) | pass; its output names `test/scrypath/guide_path_live_test.exs` (10 tests, 0 failures) | 18 |
| 9 | dialyzer | `MIX_ENV=test mix dialyzer` | pass, 0 errors | 3 |
| 10 | pre-push script | `scripts/ci/pre_push.sh` | pass on the final head after one Credo finding was fixed (first run: red, see below) | 61 |
| 11 | package | `mix verify.package` | pass | 53 |
| 12 | core | `mix verify.core --exclude integration --exclude docs_contract` | pass, 6 properties, 1579 tests, 143 excluded | 522 |
| 13 | repository contracts | `mix verify.repository_contracts`, first invocation with the escalated sandbox setting so it can write the worktree `FETCH_HEAD` | pass, 184 tests | 400 |
| 14 | repository-contracts Node half | `node scripts/ci/ui_literal_policy.cjs`, then `node --test` on the five files the CI step lists | pass, 162 tests | 590 |
| 15 | website | `npm run build` and `npm run check` in `website/` | pass, 101 checks, none failed (screenshot capture skips itself on a dirty tree) | 21 |

What the first red was: the first `scripts/ci/pre_push.sh` and `mix verify.core` runs failed Credo on `test/release/testing_guide_contract_test.exs` (a string literal with more than three quotes). It was fixed at its cause (the pinned sentence is now a sigil heredoc) in its own commit, and format, the pre-push script, core, package, backend, dialyzer, repository contracts and the Node half were run again on the fixed head. A live smoke run of the guide's tagged test also ran once against the keyed server (see below).

Live smoke test of the guide: the guide's whole test file set was run once against the keyed Meilisearch container (the harness with the `:integration` tag included and the server URL and key in the environment): 9 tests, 0 failures, including the tagged live test. This is a throwaway check and is not part of CI.

Planned skips, each with its reason:

- `ops-ui`: no `scrypath_ops` change. The hosted lane still runs because `lib/` changed; the lib diff is documentation only (see Lib behavior equality), so this is a known risk, not an assumption.
- `ecommerce-mounted` and the other Docker browser lanes: no `scrypath_ops` or ecommerce change.
- Elixir 1.17 compatibility cells: that toolchain is not available locally. Advisory in CI.
- Advisory `deep-quality`, `phoenix-example`, `ecommerce-e2e` and `coverage`.

lanes_sha: 9c58626f95afceace1a0c7ee0880efd2e8bc287d

## Sentinels

The list is in `201-SENTINELS.md`: 16 phrases (8 for the guide's sections, 8 for the documentation fixes). Each phrase is in its built page under `doc/`, is absent from the same source file at the tag `scrypath-v0.4.1`, and is copied into a contract test that guards its source.

## Lib behavior equality

- `bash .planning/phases/201-testing-guide/201-lib-equality/run.sh <repo> scrypath-v0.4.1 HEAD <scratch>` printed `modules a=102 b=102 only-a=[] only-b=[] changed=[]` and exited 0 on the code head.
- Planted check: with `max_attempts: 8` changed to `9` in `lib/scrypath/oban/upsert_worker.ex` in the head tree, the same command printed `changed=[Scrypath.Oban.UpsertWorker]` and exited 1.
- File guards: `git diff --name-only scrypath-v0.4.1..HEAD -- mix.lock scrypath_ops/lib` printed nothing; the changed lib files are only `lib/scrypath.ex` and `lib/scrypath/oban.ex`; the `mix.exs` diff holds only the two `testing-your-app` lines and the trailing comma on the `guides/common-mistakes.md` entry.

## Deviations from the plan

- The two worker names are written in the guide as quoted strings (`"Scrypath.Oban.UpsertWorker"`), not as bare module names. Both modules are `@moduledoc false`, and ExDoc warns on a backticked reference to a hidden module, which fails `mix docs --warnings-as-errors`. `guides/telemetry.md` already names them as strings, and the strings are what a job stores in its `worker` column. The boxed sentence says "worker names" instead of "worker modules". The contract test pins the new wording.
- The guide's tagged live test was verified once by hand against the keyed container (above); CI does not run it.
