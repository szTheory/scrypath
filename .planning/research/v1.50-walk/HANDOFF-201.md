# Handoff to Phase 201 (from the fresh-consumer walk)

Label: maintainer-side friction evidence, not outside-adopter evidence

Ranking: ordinal (severity, then seen in both runs, then earlier task, then cheaper fix)

All five items below were seen in both runs, so the second key is a tie; the order is severity, then earlier task, then cheaper fix.
F-06 is an instrument limit, not a library or docs item, and is listed apart.

| rank | id | source | task | severity | split rule applied | what to do | interim note |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | F-01 | walk | T4 | workaround | small documentation fix | add one config block for the Oban path (`sync_mode: :oban`, `oban:`, `oban_queue:`) to the sync guide and Scrypath.Oban; state that there is no default queue name | the config example is the docs workaround; no library change needed |
| 2 | F-02 | walk | T5 | workaround | not small | the planned testing guide; teach the real seam if one exists for adopters, and say plainly if none does | interim: a guide that shows a local fake HTTP server is a docs workaround for a possible library gap (see the block below) |
| 3 | F-03 | walk | T6 | workaround | small documentation fix | document the search result shape (`records`, `page.total_hits`, `page.total_pages`) as a `Scrypath.SearchResult` entry or in the Phoenix pagination example | none |
| 4 | F-04 | walk | T3 | confusion | small documentation fix | one sentence and a link next to `sort:`: with default ranking rules a sort only breaks ties after relevance; point to `ranking_rules` | none |
| 5 | F-05 | walk | T7 | nit | small documentation fix | one line on the operator tasks page naming where the Meilisearch key is read from | none |

Anything touching FLOW-02 is marked not small: F-02 is not small because a supported test seam for adopters would be new public API.
Walk-found documentation fixes ship only at release point 2, so a rerun can see them.

T5 baseline: no 0.4.1 guide teaches req_options or Req.Test. This is the gap, stated as found; the task was not tuned to produce it.
Both walkers invented their own route (r1 tested the error path only, r2 wrote a fake Meilisearch server).

Plan count: 199: 5, 199.1: 2, 200: 1, 201: about 2; about 10 against the about 8 accepted (D-15)
This is reported only; no plan is added.

## Not a Phase 201 item

F-06 (T2): an adopter holding only a scoped key cannot list the key's actions, so "no wildcard permission" is inferred from the
documented action list. This is a limit of what the walk can show, recorded in the blind spots.

## For the maintainer: F-02, a possible library gap

- What the adopter sees: a Phoenix team that wants fast tests with no Meilisearch running finds one line saying the library's own
  tests use fakes and `Req.Test`-style fixtures, with no way to do the same. They either skip testing search results or build their
  own fake server (r2 did, about 60 lines of test support).
- Severity: workaround, seen in both runs. No blocker.
- Recommendation: Phase 201 writes the testing guide with only what exists today (Oban `testing: :manual`, the error path, a local fake
  server). Do not add a public seam in this milestone; a supported HTTP-client option would be new public API and needs its own decision.
- Question: should the testing guide describe a supported adopter seam as a future item? (yes or no) Taken only on a yes.
