# Local mirror of the required lanes (Phase 200 close)

Label: maintainer-side friction evidence, not outside-adopter evidence

Run on the committed head named below, cheapest first, on 2026-12-09 (Elixir 1.19.0 on OTP 28.5).

| command | result | seconds |
| --- | --- | --- |
| `mix format --check-formatted` | pass | 1 |
| `scripts/ci/pre_push.sh` | pass, 11 checks | 62 |
| `mix test test/scrypath/no_human_gates_contract_test.exs test/mix/tasks/workflow_wiring_test.exs` | pass, 103 tests | 15 |
| `mix verify.core --exclude integration --exclude docs_contract` (first run) | FAIL: 1 of 1548 tests, the shipped-docs contract (the walk skeleton's `walk.seed` task and its recorded copies are Mix task sources outside the derivation's globs) | 467 |
| `mix test test/release` (focused, after the fix) | pass, 215 tests | 75 |
| `mix verify.core --exclude integration --exclude docs_contract` (rerun on the fix commit) | pass | 540 |
| `mix verify.repository_contracts` (first invocation with the escalated permission; reads committed HEAD) | pass, 184 tests | 426 |

The fix is one test-support change, commit `test(200): read the walk skeleton's repo-only seed task in the shipped-docs derivation`: it adds the skeleton's
task tree and the recorded workspace copies to `@task_source_globs` in `test/support/release/shipped_docs.ex`, which is the remedy the failing test names.
This is the one non-`.planning/` path on the branch; it is test support and is not packaged.

Skipped, with the reason: `package`, `backend`, `ops-ui`, `ecommerce-mounted`, `compatibility` (the diff holds `.planning/` paths and one
unpackaged test-support file; no library, ops UI, backend, example or dependency path changed, and `mix.exs` and `mix.lock` are untouched); advisory
`deep-quality`, `ecommerce-e2e` and `coverage` (advisory lanes). These are known risks, not assumptions: a hosted red in one of them would show on the PR.

lanes_sha: 15d04a182ce261fca780d5996308a1f5fb31cc10
