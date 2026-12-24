---
phase: "199"
slug: "documented-path-works"
# status lifecycle: draft (seeded by plan-phase) → validated (set by validate-phase §6)
# audit-milestone §5.5 distinguishes NOT-VALIDATED (draft) from PARTIAL (validated + nyquist_compliant: false) (#2117)
status: validated
nyquist_compliant: true
wave_0_complete: true
created: "2026-11-30"
---

# Phase 199 — Validation Strategy

> Per-phase validation contract for feedback sampling during execution.
> The requirement-to-test table is in [199-RESEARCH.md](199-RESEARCH.md), "Validation Architecture".

---

## Test Infrastructure

| Property | Value |
|----------|-------|
| **Framework** | ExUnit; Playwright for the mounted lane |
| **Config file** | `test/test_helper.exs` (`:integration` needs `SCRYPATH_INTEGRATION=1`; `:postgres` needs `SCRYPATH_POSTGRES_URL`) |
| **Quick run command** | `mix format --check-formatted && mix test <changed test files>` |
| **Full suite command** | `mix verify.core` (committed tree), plus the lanes under Sampling Rate |
| **Estimated runtime** | Not measured in research. The full local mirror takes tens of minutes. |

Local toolchain: `ASDF_ELIXIR_VERSION=1.19.0-otp-28 ASDF_ERLANG_VERSION=28.5`.
Keyed live mirror: see the command block in 199-RESEARCH.md. `verify.ops_ui` needs `PGPORT=5434`
on this machine because another project holds 5433.

---

## Sampling Rate

- **After every task commit:** `mix format --check-formatted` and the changed test files; `mix test test/release` after any guide edit
- **After every plan:** operator, Oban, Meilisearch and reindex unit tests; keyed `mix verify.backend` when a live file changed; `mix verify.no_optional_deps` in 199-02; `mix verify.ops_ui` after any `lib/`, `fixtures/` or `scrypath_ops/` change that a screen reads
- **Phase gate, on the committed head, cheapest first:** format, changed tests, contracts, units, `verify.no_optional_deps`, keyed `verify.backend`, `MIX_ENV=test mix dialyzer`, `scripts/ci/pre_push.sh`, `verify.package`, `verify.core`, `verify.repository_contracts`, `verify.ops_ui`, one `verify.ecommerce_mounted`
- **Max feedback latency:** the per-task quick run; long lanes run per plan and at the phase gate

---

## Per-Task Verification Map

Each plan's `<verify>` blocks carry the per-task commands. The requirement-level map (file, lane, red or
guard on current code) is the table in 199-RESEARCH.md and is not duplicated here.

| Requirement | Plan area | Primary lanes | Status |
|-------------|-----------|---------------|--------|
| PATH-01 | all (red evidence before each fix) | record in `199-REPRO.md` | ✅ green |
| PATH-02, PATH-03 | documented path | core, backend, package, ops-ui | ✅ green |
| PATH-04, PATH-05 | operator truth | core, backend, ops-ui | ✅ green |
| PATH-06 | leads, all areas | core, backend, ops-ui; record in `199-FINDINGS.md` | ✅ green |
| PATH-07, PATH-08 | reindex, promotion, ids | core, backend | ✅ green |
| FLOW-02, FLOW-03 | all | local `git diff` guards | ✅ green |

*Status: ⬜ pending · ✅ green · ❌ red · ⚠️ flaky*

---

## Wave 0 Requirements

- [x] `test/support/guides.ex` (in the first plan's test-only commit)
- [x] The eight new test files the plans create (five in 199-01, two in 199-02, one in 199-04), with three curated-list entries (`guide_path_live_test` and `reindex_live_test` in the Meilisearch smoke list, `inspect_postgres_test` in the Postgres list)
- [x] A stateful fake index client for the concurrent-rebuild tests; fake `get_index` and `delete_index` additions
- [x] A "requires a keyed server" helper in `test/support/meilisearch_integration.ex`
- Framework install: none

---

## Manual-Only Verifications

All phase behaviors have automated verification. FLOW-01 (no release merge without the maintainer's yes)
and FLOW-04 (milestone-end review, after Phase 201) are recorded decisions, not phase behaviors.

Limits the automated evidence does not cover (recorded, not claimed):

- The controller and LiveView examples in `getting-started.md` and `phoenix-walkthrough.md` are checked as
  parsed code; they do not run inside a Phoenix app.
- No test runs against Oban Pro, MySQL or a Meilisearch version other than 1.15.
- The changed ScrypathOps screens were not exercised in a live browser, and the `npm run ui:review` route on
  the retained preview has not run (199-RELEASE.md).

---

## Validation Sign-Off

- [x] All tasks have `<automated>` verify or Wave 0 dependencies
- [x] Sampling continuity: no 3 consecutive tasks without automated verify
- [x] Wave 0 covers all MISSING references
- [x] No watch-mode flags
- [x] Feedback latency within the per-task quick run
- [x] `nyquist_compliant: true` set in frontmatter

**Validated:** 2026-12-01, by the execute-phase orchestrator. Hosted CI on the release commit (run 46707004258)
ran core, backend (six keyed live files and the two Postgres files), package, repository contracts, ops-ui and
the mounted lane green.

## Validation Audit 2026-12-01

| Metric | Count |
|---|---|
| Gaps found | 0 |
| Resolved | 0 |
| Escalated | 0 |
