---
phase: "205"
slug: "copy-owner-and-domain-language"
status: draft
nyquist_compliant: false
wave_0_complete: false
created: "2026-12-28"
---

# Phase 205 — Validation Strategy

> Per-phase validation contract for feedback sampling during execution.

---

## Test Infrastructure

| Property | Value |
|----------|-------|
| **Framework** | ExUnit (Elixir 1.19 / OTP 28), `Phoenix.LiveViewTest`, `LazyHTML` |
| **Config file** | `scrypath_ops/test/test_helper.exs` (Ecto sandbox `:manual`), `scrypath_ops/config/test.exs` |
| **Quick run command** | `cd scrypath_ops && mix test test/scrypath_ops/copy_test.exs test/scrypath_ops_web/copy_rules_contract_test.exs test/scrypath_ops_web/catalog_contract_test.exs` |
| **Full suite command** | `mix verify.ops_ui` from the repo root (Postgres reachable on `PGPORT`) |
| **Estimated runtime** | quick ~30 s; full lane ~7 min |

---

## Sampling Rate

- **After every task commit:** Run the quick run command.
- **After every plan wave:** Run `mix verify.ops_ui`.
- **Before `/gsd-verify-work`:** Full suite must be green.
- **Max feedback latency:** 60 seconds for the focused files.

---

## Per-Task Verification Map

> The plan's `<verify>` block is authoritative; this map is the sampling subset. Where they differ, run the plan's command.

| Task ID | Plan | Wave | Requirement | Threat Ref | Secure Behavior | Test Type | Automated Command | File Exists | Status |
|---------|------|------|-------------|------------|-----------------|-----------|-------------------|-------------|--------|
| 205-01-01 | 01 | 1 | COPY-01 | — | N/A | unit | `cd scrypath_ops && mix test test/scrypath_ops/copy_test.exs` | ❌ W0 | ⬜ pending |
| 205-01-02 | 01 | 1 | COPY-01, GATE-02 | — | N/A | unit + contract | `cd scrypath_ops && mix test test/scrypath_ops/copy_test.exs test/scrypath_ops_web/copy_rules_contract_test.exs test/scrypath_ops_web/reskin_component_contract_test.exs test/scrypath_ops_web/live/posture_live_test.exs test/scrypath_ops_web/live/sync_drift_live_test.exs test/scrypath_ops_web/ops_shell_contract_test.exs test/scrypath_ops_web/live/help_live_test.exs` | ❌ W0 | ⬜ pending |
| 205-01-03 | 01 | 1 | COPY-01, GATE-01 | — | N/A | unit | `cd scrypath_ops && mix test test/scrypath_ops/copy_test.exs` | ❌ W0 | ⬜ pending |
| 205-02-01 | 02 | 2 | COPY-03 | — | N/A | unit + contract | `cd scrypath_ops && mix test test/scrypath_ops/copy_test.exs test/scrypath_ops_web/copy_rules_contract_test.exs` | ❌ W0 | ⬜ pending |
| 205-02-02 | 02 | 2 | COPY-03, GATE-02 | — | N/A | contract | `cd scrypath_ops && mix test test/scrypath_ops_web/copy_rules_contract_test.exs` | ❌ W0 | ⬜ pending |
| 205-03-01 | 03 | 3 | COPY-02 | — | N/A | contract | `cd scrypath_ops && mix test test/scrypath_ops_web/copy_rules_contract_test.exs` | ❌ W0 | ⬜ pending |
| 205-03-02 | 03 | 3 | COPY-02, GATE-02 | — | N/A | contract | `cd scrypath_ops && mix test test/scrypath_ops_web/copy_rules_contract_test.exs test/scrypath_ops_web/catalog_contract_test.exs` | ❌ W0 | ⬜ pending |
| 205-04-01 | 04 | 4 | COPY-04 | — | N/A | contract | `cd scrypath_ops && mix test test/scrypath_ops_web/copy_rules_contract_test.exs` | ❌ W0 | ⬜ pending |
| 205-04-02 | 04 | 4 | COPY-04 | — | N/A | unit + contract | `cd scrypath_ops && mix test test/scrypath_ops_web/copy_rules_contract_test.exs test/scrypath_ops_web/live/sync_drift_live_test.exs` | ❌ W0 | ⬜ pending |
| 205-04-03 | 04 | 4 | COPY-04, GATE-01, GATE-02 | — | N/A | contract | `mix verify.ops_ui` | ❌ W0 | ⬜ pending |
| 205-05-01 | 05 | 5 | GATE-02, GATE-03 | — | N/A | process + unit | `mix test test/mix/tasks/workflow_wiring_test.exs` | ✅ existing | ⬜ pending |
| 205-05-02 | 05 | 5 | GATE-03, GATE-04 | — | N/A | process + CI | `scripts/ci/pre_push.sh` then hosted `ops-ui` | ✅ existing | ⬜ pending |

*Status: ⬜ pending · ✅ green · ❌ red · ⚠️ flaky*

---

## Wave 0 Requirements

- [ ] `scrypath_ops/lib/scrypath_ops/copy.ex` — the owner.
- [ ] `scrypath_ops/test/scrypath_ops/copy_test.exs` — golden table, strict raise, owner↔glossary↔rules coverage, planted mismatch.
- [ ] `scrypath_ops/test/support/avoid_rules.json` — reviewed machine form of every `_Avoid_` line with `allowed_in` and `delegated` entries.
- [ ] `scrypath_ops/test/support/copy_hit_baseline.json` — shrink-only baseline, empty at close.
- [ ] Extend `scrypath_ops/test/support/copy_rules.ex` — `avoid_rules/0`, `tokens/2`, baseline comparison, internal-term check.
- [ ] Extend `scrypath_ops/test/support/copy_rules.json` — `exempt_paths` for the new files; shrink `not_covered`; remove definition-only status rows.
- [ ] Extend the two contract tests — surface and variation scans, baseline, planted failures.

*No framework install; ExUnit, LazyHTML and Jason are present.*

---

## Manual-Only Verifications

All phase behaviours have automated verification. The maintainer's guardrail (drop or shrink a ratchet that costs more than it catches) is a judgment recorded in the phase artifacts, not a UAT step.

---

## Validation Sign-Off

- [ ] All tasks have `<automated>` verify or Wave 0 dependencies
- [ ] Sampling continuity: no 3 consecutive tasks without automated verify
- [ ] Wave 0 covers all MISSING references
- [ ] No watch-mode flags
- [ ] Feedback latency < 60s
- [ ] `nyquist_compliant: true` set in frontmatter

**Approval:** pending
