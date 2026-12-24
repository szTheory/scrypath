---
phase: "199"
slug: "documented-path-works"
status: verified
# threats_open = count of OPEN threats at or above workflow.security_block_on severity (the blocking gate)
threats_open: 0
asvs_level: 1
created: "2026-12-01"
---

# Phase 199 — Security

> Per-phase security contract: threat register, accepted risks, and audit trail.

---

## Trust Boundaries

| Boundary | Description |
|----------|-------------|
| adopter app -> Meilisearch | API key and settings writes cross here; a master key in app config is the adopter's risk |
| guide text -> adopter code | adopters copy fences verbatim; a fence that teaches the master key or drops settings is a defect |
| test harness -> keyed server | live tests hold the throwaway master key and create scoped keys |
| host database (oban_jobs) -> Scrypath | stored job args and error text are untrusted data written by any app code |
| Scrypath operator results -> Mix output, screens, agents | whatever the reader returns is printed or rendered |
| Meilisearch task API -> Scrypath | paging, `total` and `next` come from the server or a proxy; a scoped key changes what is visible |
| Scrypath operator results -> operators and screens | an empty list is read as "nothing wrong" |
| reindex runs -> Meilisearch index namespace | separate nodes or processes share index names; the task queue is the only serialization point |
| reconcile report -> ScrypathOps promotion | the screen acts (swaps) on what reconcile reports |
| agent -> GitHub and Hex | merges, release PR edits and publishing are trust-establishing actions |
| main checkout -> branch switches | uncommitted work in the checkout can be lost or carried to the wrong branch |

---

## Threat Register

File and line evidence per threat is in the audit of 2026-12-01; the mitigation column is the plan-time text.

| Threat ID | Category | Component | Severity | Disposition | Mitigation | Status |
|-----------|----------|-----------|----------|-------------|------------|--------|
| T-199-01 | Information disclosure | guides/golden-path.md config prose | medium | mitigate | Config fence reads the key from SCRYPATH_MEILISEARCH_API_KEY; prose says to use a scoped key with the eight D-09 actions, never the master key; the live describe proves that exact action list works | closed |
| T-199-02 | Tampering | Scrypath.apply_settings/2 index creation | low | mitigate | Create only after a GET returns 404, with the schema document_id as primary key; a failed create task is returned, never ignored (apply_settings_test) | closed |
| T-199-03 | Tampering | Settings.resolve/2 sortable union | medium | mitigate | Union keeps every explicit entry; no key sent when nothing is declared (test); upgrade note tells adopters hand-set sortables are removed and to run settings.read first | closed |
| T-199-04 | Information disclosure | MeilisearchIntegration keyed helper | low | mitigate | require_keyed_server!/0 prints the docker instruction, whose only key is the committed throwaway CI key already public in this plan; it never prints the configured SCRYPATH_MEILISEARCH_API_KEY value or a scoped key; scoped keys are deleted in on_exit | closed |
| T-199-05 | Information disclosure | Inspect.read/3 returned args and errors | high | mitigate | Allowlist of eight args keys compared as strings, first line of the last error only, no exception message in error terms (D-24); inspect_test asserts a meilisearch_url arg is dropped | closed |
| T-199-06 | Denial of service | per-state queue queries | medium | mitigate | 501-row limit, completed limited to the newest 100,000 ids, 2 s per query and 5 s total budget returning the timeout error (D-22); tested with an exhausted budget | closed |
| T-199-07 | Repudiation | sync_status and plain failed_sync_work in :oban mode | high | mitigate | observed? false with a reason when not read; plain list errors per D-02; inspect_test proves both | closed |
| T-199-08 | Tampering | stored worker and args strings | medium | mitigate | No atom creation from stored strings; acceptance gate on String.to_atom count | closed |
| T-199-09 | Spoofing | reading a guessed table or prefix | medium | mitigate | No fallback repo, name or prefix (D-19); Postgres test with prefix jobs and a prepare_query repo that rejects non-Oban queries | closed |
| T-199-10 | Repudiation | status and failed-work lists from a cut read | high | mitigate | Per-status windows; truncated_lists names every cut list; planted empty-partial test (D-27, D-29) | closed |
| T-199-11 | Information disclosure | key scoped to other indexes | high | mitigate | First page empty with total above zero returns task_history_not_visible (D-30); live scoped-key test | closed |
| T-199-12 | Denial of service | four windows per call | low | accept | Bounded by task_history_limit per status (default 1,000) and limit 1 for reconcile visibility; measured about 11 ms median for four windows locally (note D) | closed |
| T-199-13 | Tampering | a fake or proxy that ignores statuses | low | mitigate | Keep only statuses belonging to each window; tasks_test case for a foreign status | closed |
| T-199-14 | Tampering | reindex leftover deletion | high | mitigate | Delete only the default __reindex name, only when live existed before the run and the target is not newer by parsed createdAt; refusal cases tested with the stateful fake (D-04, D-39) | closed |
| T-199-15 | Tampering | concurrent reindex runs | high | mitigate | Claim index plus re-read under the claim; claim kept on an unknown delete outcome; race evidence against the plain version recorded before the claim (D-52) | closed |
| T-199-16 | Elevation of privilege | ScrypathOps promotion of an old index | high | mitigate | cutover :completed by index age blocks promotion with prepared_index_not_newer ahead of other checks; fail closed on a missing target or unreadable timestamp (D-34); createdAt movement pinned live | closed |
| T-199-17 | Tampering | primaryKey param on writes to an index keyed differently | medium | mitigate | Loud server rejection instead of silent record collapse; upgrade note tells adopters to rebuild such an index (D-40) | closed |
| T-199-18 | Repudiation | release without consent | high | mitigate | checkpoint:decision with gate blocking-human before any release-PR merge; Task 3 precondition requires the recorded yes (FLOW-01, D-50) | closed |
| T-199-19 | Information disclosure | PR body, commits, planning files | low | mitigate | Home-path and account-name guard on the branch diff and PR text before push (FLOW-03) | closed |
| T-199-20 | Tampering | release version from the override block | medium | mitigate | Release-As last inside the only override block, no marker earlier, release PR checked to read 0.4.0 before asking; documented recovery (D-47) | closed |
| T-199-21 | Tampering | working tree across the release-branch switch | medium | mitigate | git status disposition before the switch; the three protected config files carried untouched; no stash, discard or reset; a refused switch stops with a report (Task 1 step 8) | closed |
| T-199-22 | Tampering | retained maintainer preview during the step 6a refresh | medium | mitigate | Fast-forward only, never stash, discard, reset or force; pending local files inventoried first; web service recreated with the seed-disabled override; row counts compared before and after, unequal counts stop the step; storybook restarted only with its recorded commands, never signaling another project's process | closed |
| T-199-SC (01) | Tampering | npm/pip/cargo/hex installs | high | mitigate | No package is installed or changed; the FLOW-02 git diff guard on mix.exs and lock files must exit 0 | closed |
| T-199-SC (02) | Tampering | npm/pip/cargo/hex installs | high | mitigate | No package added; Oban stays optional and verify.no_optional_deps must pass; dependency files unchanged (git diff guard) | closed |
| T-199-SC (03) | Tampering | npm/pip/cargo/hex installs | high | mitigate | No package added; dependency-file git diff guard must exit 0 | closed |
| T-199-SC (04) | Tampering | npm/pip/cargo/hex installs | high | mitigate | No library dependency added (199-05 runs the mix.exs and lock diff guard); the smoke script's dry run installs scrypath from the working checkout and only the ecto_sqlite3 version already locked in mix.lock | closed |
| T-199-SC (05) | Tampering | npm/pip/cargo/hex installs | high | mitigate | No library dependency added (mix.exs and lock diff guard in Task 1 step 3); the review uses the Playwright CLI already installed (`--no-install`); the smoke script installs only the published scrypath and the ecto_sqlite3 version already locked in mix.lock | closed |

*Severity: critical > high > medium > low; only open threats at or above `high` count toward threats_open.*

---

## Accepted Risks Log

| Risk ID | Threat Ref | Rationale | Accepted By | Date |
|---------|------------|-----------|-------------|------|
| AR-199-01 | T-199-12 | Four history windows per call, each bounded (1,000 per status by default; reconcile visibility uses 1). An adopter can set `task_history_limit` higher and nothing caps it. | plan-time disposition `accept` | 2026-11-30 |
| AR-199-02 | T-199-16, T-199-07 | On an unsupported Oban engine, promotion stays available while queued and failed sync jobs are unknown; the screen says the queue was not checked (D-55). | maintainer | 2026-12-01 |
| AR-199-03 | T-199-11 | Reindex with cutover and promotion need a key whose index list is `*`, because an index-limited key cannot read the swap task. Shipped documented, no code fix (D-56). | maintainer | 2026-12-01 |
| AR-199-04 | T-199-16 | Promotion during a running reindex is not blocked and can put old data live. Stated in the upgrade notes; open, not fixed in this phase. | maintainer | 2026-11-30 |
| AR-199-05 | T-199-15 | A short-lived claim index, and the three D-52 consequences (leftovers that need manual deletion). | maintainer | 2026-11-30 |

---

## Security Audit Trail

| Audit Date | Threats Total | Closed | Open | Run By |
|------------|---------------|--------|------|--------|
| 2026-12-01 | 27 | 27 | 0 | gsd-security-auditor (read-only, ASVS 1, block on high) |

Audit notes, none blocking: the Hex smoke resolved transitive dependencies fresh from Hex (ecto 3.15.0 where
`mix.lock` has 3.14.x); the branch-switch safeguard (T-199-21) is proven by the reflog and the untouched files,
but the per-path disposition step was not written down.

---

## Sign-Off

- [x] All threats have a disposition (mitigate / accept / transfer)
- [x] Accepted risks documented in Accepted Risks Log
- [x] `threats_open: 0` confirmed
- [x] `status: verified` set in frontmatter

**Approval:** verified 2026-12-01 by automated audit; accepted risks name who accepted each.
