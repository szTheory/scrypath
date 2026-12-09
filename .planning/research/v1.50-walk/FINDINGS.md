# Fresh-consumer walk: merged findings (Phase 200)

Label: maintainer-side friction evidence, not outside-adopter evidence

Two same-protocol walks (`r1`, `r2`) of published scrypath 0.4.1 by one model (`claude-sonnet-5-5`, Claude Code 2.1.340), working
from HexDocs only, against a keyed production-mode Meilisearch, in a throwaway container. Both runs are `status: valid`. A third run
was not needed: neither run has a blocker finding, so there was nothing to disagree about.

## What happened, in plain words

- Both walkers finished all seven tasks, and the grader passed every task in both runs (grader exit 0 on T1 to T7, twice).
  Each walk took about six minutes of session time and about 53 to 59 turns.
- The pass is weak evidence. It is the same model family that helped write the docs, it is greenfield, and it shows no demand.
  The useful part is where the documentation made the work harder.
- Findings: 6 distinct items. By severity: 3 workaround (F-01, F-02, F-03), 1 confusion (F-04), 2 nit (F-05, F-06); by bucket: 5 documentation gaps, 1 environment
  (an instrument limit). No library bug was found, no blocker, no app error. All six showed up in both runs (F-01 at a lower severity in r2).
- Because workaround findings exist, this is not a null result. No `NULL-RESULT` section is written and none is padded in.

## Per-task table (grader exit code per run, effort)

Effort is counted from the digests: tool calls per task, and the distinct scrypath 0.4.1 pages the digest names (loops over a page
list are not expanded, so pages are a lower bound). Attempts come from each finding.

| Task | What it asked | r1 grader | r2 grader | r1 tool calls / pages | r2 tool calls / pages | Findings |
| --- | --- | --- | --- | --- | --- | --- |
| T1 | set up the library and its settings | 0 pass | 0 pass | 14 / 6 | 12 / 5 | none |
| T2 | connect with a non-master key | 0 pass | 0 pass | 2 / 0 | 2 / 0 | F-06 (instrument limit) |
| T3 | sync, search, filter, sort | 0 pass | 0 pass | 9 / 3 | 11 / 2 | F-04 |
| T4 | the Oban path | 0 pass | 0 pass | 9 / 4 | 7 / 1 | F-01 |
| T5 | tests with no server | 0 pass | 0 pass | 6 / 2 | 3 / 1 | F-02 |
| T6 | paged LiveView search | 0 pass | 0 pass | 10 / 1 | 13 / 3 | F-03 |
| T7 | recover a planted failed sync | 0 pass | 0 pass | 8 / 0 | 4 / 0 | F-05 |

## Findings (each once; `seen_in_runs` means reproducibility, not prevalence)

| id | task | severity | bucket | seen_in_runs | what the adopter hits | suggested fix |
| --- | --- | --- | --- | --- | --- | --- |
| F-01 | T4 | workaround (r1), confusion (r2) | docs_gap | r1, r2 | the Oban path needs `sync_mode`, `oban` and `oban_queue` in config; no page shows them together, and the default queue name is not stated. r1 learned the option name from a runtime error | one config example in the sync guide and on Scrypath.Oban |
| F-02 | T5 | workaround | docs_gap (and a possible library gap) | r1, r2 | no guide teaches an adopter to test search code without a server. r1 tested only the error path; r2 wrote its own fake Meilisearch HTTP server | a testing guide, planned for Phase 201; a supported seam would be new public API |
| F-03 | T6 | workaround | docs_gap | r1, r2 | the shape of a search result (`page.total_hits`, `page.total_pages`) is not in the published docs; both walkers printed a live result to find it | document the result shape |
| F-04 | T3 | confusion | docs_gap | r1, r2 | with default ranking rules, `sort:` only breaks ties after relevance, so "newest first" is not strict; both found `ranking_rules` in the relevance page after testing | one sentence and a link next to `sort:` |
| F-05 | T7 | nit | docs_gap | r1, r2 | the operator tasks page does not say where the Meilisearch key is read from | one line |
| F-06 | T2 | nit | environment | r1, r2 | with only a scoped key the walker cannot list its own actions, so "no wildcard" is inferred | none for the library |

Full records with anchors, pages read in order and verbatim symptoms are in `runs/r1/findings.md` and `runs/r2/findings.md`
(finding ids differ by run: r1 F-r1-01..06, r2 F-r2-01..06; the table above merges them).

Id map: F-01 = F-r1-01 / F-r2-01; F-02 = F-r1-02 / F-r2-02; F-03 = F-r1-03 / F-r2-03; F-04 = F-r1-04 / F-r2-04;
F-05 = F-r1-05 / F-r2-05; F-06 = F-r1-06 / F-r2-06.

## Grader defects

None recorded. The grader passed every task in both runs and its self-test (reference 7/7, 34 of 34 planted breaks caught, three
identical runs, 2026-12-09) was green on the same protocol tree.

## Invalid or blocked runs

None. Runs started: 2 (`r1`, `r2`). Records: 2.

## Provenance and isolation

- Provenance flags: 0 in both runs, `contaminated=false`. The canary page (the settings step) was read from the docs in both runs.
- Transcript, session and proxy-log scans: no forbidden read logged in either run.
- The master key never reached the walker; the post-run scan found no token, master key or Anthropic key shape.
- Isolation facts the model-bound smoke established before any walk, and what it changed, are in `protocol/isolation.md`
  (permission mode, the subprocess scrub being off, the canary rule, five built-in plugins that cannot be switched off).

## Measured cost

r1: 342 s, 59 turns, about 0.93 USD at list price; r2: 369 s, 53 turns, about 0.82 USD at list price. The walks spent subscription
limits, so nothing was charged in dollars. The smoke cost under 0.05 USD of the same kind.

## Blind spots (what this does not show)

Same model family as the doc authors; one greenfield app; prior knowledge of the library cannot be removed (no flag raised, but the
model may still know it); fetched pages are partly reduced by a fetch tool; the tasks name outcomes, so a passing solution can be
shallow (r1's T5 tested only the error path and still passed); two runs give an agreement signal, not a rate; the walk shows no
demand. The walker's subprocess environment scrub was off, so a walker that printed its environment would have shown the token
variable; the post-run scan found none.
