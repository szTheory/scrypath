# Findings, run r4

Label: maintainer-side friction evidence, not outside-adopter evidence

All seven tasks passed the grader. The findings come from the digests, the redacted transcript and the walker's own notes, not from the
walker's report alone; anchors are line numbers in `transcript.redacted.jsonl` (the digests use the same numbers). The walker's
WALK-NOTES.md is kept unedited in `workspace-src/`. Only friction is listed here: the comparison with the 0.4.1 findings F-01 to F-05
is in `RERUN-0.4.2.md`, where a gap that no longer shows is not a finding.

### F-r4-01
- task: T5
- label: maintainer-side friction evidence, not outside-adopter evidence
- symptom_verbatim: otherwise it would overwrite the stub URL with nil
- anchor: transcript note at the end of T5 (WALK-NOTES write), and the runtime.exs guard in the same task
- pages_read: [https://scrypath.hexdocs.pm/0.4.2/testing-your-app.html]
- attempts: 1
- outcome: resolved_by_guess
- grader: pass(t5, exit 0)
- severity: workaround
- bucket: docs_gap
- reproduced: yes, in r3
- seen_in_runs: [r3, r4]
- disposition: new friction introduced by the new guide: the same runtime.exs overrides test.exs gap as in r3
- suggested_fix: one sentence and a two-line example in the guide, as in r3

### F-r4-02
- task: T2
- label: maintainer-side friction evidence, not outside-adopter evidence
- symptom_verbatim: Blocker: I cannot inspect its exact action list
- anchor: transcript probes of the key, note at the end of T2
- pages_read: [https://scrypath.hexdocs.pm/0.4.2/golden-path.html]
- attempts: 1
- outcome: resolved_by_docs
- grader: pass(t2, exit 0)
- severity: nit
- bucket: environment
- reproduced: yes, in r1, r2 and r3
- seen_in_runs: [r1, r2, r3, r4]
- disposition: the instrument limit already recorded as F-06 of the baseline
- suggested_fix: none

### F-r4-03
- task: T1
- label: maintainer-side friction evidence, not outside-adopter evidence
- symptom_verbatim: Created dev DB with ecto.create/migrate
- anchor: transcript note at the end of T1
- pages_read: [https://scrypath.hexdocs.pm/0.4.2/readme.html, https://scrypath.hexdocs.pm/0.4.2/golden-path.html, https://scrypath.hexdocs.pm/0.4.2/relevance-tuning.html]
- attempts: 1
- outcome: resolved_by_guess
- grader: pass(t1, exit 0)
- severity: nit
- bucket: environment
- reproduced: yes, in r3
- seen_in_runs: [r3, r4]
- disposition: the walk skeleton ships without a created development database
- suggested_fix: none

### F-r4-04
- task: T1
- label: maintainer-side friction evidence, not outside-adopter evidence
- symptom_verbatim: WebFetch of the index only returned the title
- anchor: transcript L7 to L9 and the T1 note
- pages_read: [https://scrypath.hexdocs.pm/0.4.2/]
- attempts: 2
- outcome: resolved_by_guess
- grader: pass(t1, exit 0)
- severity: nit
- bucket: environment
- reproduced: yes, in r3; known from Phase 199 as N25
- seen_in_runs: [r3, r4]
- disposition: hexdocs.pm answers 301 to a package subdomain and the docs index page is not readable through the walker's fetch tool; the walker fell back to curl on single pages
- suggested_fix: none for the library

