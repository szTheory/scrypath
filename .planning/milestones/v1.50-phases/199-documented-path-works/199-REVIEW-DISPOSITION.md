---
phase: 199
review: 199-REVIEW.md
titles: json
findings:
  - id: CR-01
    severity: critical
    disposition: deferred
    title: "A queued index swap is invisible, so a second promotion can put the old data back"
  - id: CR-02
    severity: critical
    disposition: deferred
    title: "A failed reindex leaves a partial or empty index that is offered as ready for promotion"
  - id: CR-03
    severity: critical
    disposition: fixed
    title: "The documented `--action backfill` command always raises"
  - id: WR-01
    severity: warning
    disposition: deferred
    title: "On a fresh install, Scrypath's own calls make a prepared index read as old data, and the next reindex deletes it"
  - id: WR-02
    severity: warning
    disposition: open
    title: "Retry drops the job's own Meilisearch URL, so the replacement job can write to another server"
  - id: WR-03
    severity: warning
    disposition: open
    title: "Reindex discards the real reason when the leftover cannot be read or claimed"
  - id: WR-04
    severity: warning
    disposition: fixed
    title: "`Scrypath.reindex/2` has no documentation although it now deletes indexes"
  - id: IN-01
    severity: info
    disposition: open
    title: "The pending-cutover branches cannot be reached against a real server"
  - id: IN-02
    severity: info
    disposition: open
    title: "Reindex action handling is left over in the Mix helpers"
  - id: IN-03
    severity: info
    disposition: open
    title: "During a first build, filtered searches are likely to fail instead of returning nothing"
  - id: IN-04
    severity: info
    disposition: open
    title: "A drift line says an apply would remove values that an apply leaves alone"
open: 6
fixed: 2
deferred: 3
total: 11
recorded: 2026-12-01T19:09:40.661Z
---

# Phase 199: Code Review Disposition

| Finding | Severity | Disposition | Source |
|---------|----------|-------------|--------|
| CR-01 | critical | deferred | advice corrected in Phase 199.1; code deferred to SWAP-01 and PROMO-01 (REQUIREMENTS.md), revisit when either is planned or on an adopter report |
| CR-02 | critical | deferred | advice corrected in Phase 199.1; code deferred to SWAP-01 and PROMO-01 (REQUIREMENTS.md), revisit when either is planned or on an adopter report |
| CR-03 | critical | fixed | Phase 199.1 |
| WR-01 | warning | deferred | advice corrected in Phase 199.1; code deferred to SWAP-01 and PROMO-01 (REQUIREMENTS.md), revisit when either is planned or on an adopter report |
| WR-02 | warning | open | revisit with the next change to retry or reindex |
| WR-03 | warning | open | revisit with the next change to retry or reindex |
| WR-04 | warning | fixed | Phase 199.1 |
| IN-01 | info | open | revisit with the next change to retry or reindex |
| IN-02 | info | open | revisit with the next change to retry or reindex |
| IN-03 | info | open | revisit with the next change to retry or reindex |
| IN-04 | info | open | revisit with the next change to retry or reindex |

Dispositions: `open` (recorded, not yet triaged), `fixed`, `skipped`, `deferred`.
Set `deferred` by hand and put the reason in the Source cell; both are preserved. A `|` in the reason is kept as prose and escaped on the next run.
Re-running the gate keeps every row it can. A row the current review no longer reports is kept and its Source cell flagged, so a finding does not leave this record silently. ONE exception: when a finding id is REUSED by a different finding, the earlier decision cannot keep a row — the id is taken — and it is dropped. A RECORDED decision (anything but `open`) is named on the console when that happens; a row still at `open` is replaced silently, because `open` records no decision to lose.
