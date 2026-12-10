# Findings, run r3

Label: maintainer-side friction evidence, not outside-adopter evidence

All seven tasks passed the grader. The findings come from the digests, the redacted transcript and the walker's own notes, not from the
walker's report alone; anchors are line numbers in `transcript.redacted.jsonl` (the digests use the same numbers). The walker's
WALK-NOTES.md is kept unedited in `workspace-src/`. Only friction is listed here: the comparison with the 0.4.1 findings F-01 to F-05
is in `RERUN-0.4.2.md`, where a gap that no longer shows is not a finding.

### F-r3-01
- task: T5
- label: maintainer-side friction evidence, not outside-adopter evidence
- symptom_verbatim: because runtime.exs would override test.exs
- anchor: transcript L106 (the walker wraps the Scrypath block in runtime.exs in `if config_env() != :test` after writing the stub into config/test.exs), L118 (its note)
- pages_read: [https://scrypath.hexdocs.pm/0.4.2/testing-your-app.html]
- attempts: 1
- outcome: resolved_by_guess
- grader: pass(t5, exit 0)
- severity: workaround
- bucket: docs_gap
- reproduced: yes, in r4
- seen_in_runs: [r3, r4]
- disposition: new friction introduced by the new guide: it says to put the stub in `config/test.exs`, and the golden path puts the Scrypath config in `config/runtime.exs`, which is evaluated after `config/test.exs` and replaces the stub settings; the guide does not say so
- suggested_fix: one sentence and a two-line example in the guide: when the Scrypath block lives in runtime.exs, guard it with `if config_env() != :test` or move the test settings into runtime.exs

### F-r3-02
- task: T6
- label: maintainer-side friction evidence, not outside-adopter evidence
- symptom_verbatim: after I killed the dev server mid-job
- anchor: transcript L144 to L156 (jobs left in executing, Lifeline plugin added)
- pages_read: [https://scrypath.hexdocs.pm/0.4.2/golden-path.html]
- attempts: 1
- outcome: resolved_by_guess
- grader: pass(t6, exit 0)
- severity: nit
- bucket: app_error
- reproduced: no
- seen_in_runs: [r3]
- disposition: walker's own doing: it stopped the dev server while an Oban job ran; not a library or docs item
- suggested_fix: none

### F-r3-03
- task: T2
- label: maintainer-side friction evidence, not outside-adopter evidence
- symptom_verbatim: I cannot list its exact actions
- anchor: transcript L56 to L68 (probes of /keys, /stats, /version; note at L68)
- pages_read: [https://scrypath.hexdocs.pm/0.4.2/golden-path.html]
- attempts: 1
- outcome: resolved_by_docs
- grader: pass(t2, exit 0)
- severity: nit
- bucket: environment
- reproduced: yes, in r1 and r2 (finding F-06 of the baseline)
- seen_in_runs: [r1, r2, r3, r4]
- disposition: the instrument limit already recorded as F-06 of the baseline: a scoped key cannot list its own actions
- suggested_fix: none

### F-r3-04
- task: T1
- label: maintainer-side friction evidence, not outside-adopter evidence
- symptom_verbatim: database "walk_app_dev" does not exist
- anchor: transcript L31 to L46 (insert fails, then ecto.setup)
- pages_read: [https://scrypath.hexdocs.pm/0.4.2/readme.html, https://scrypath.hexdocs.pm/0.4.2/golden-path.html]
- attempts: 2
- outcome: resolved_by_guess
- grader: pass(t1, exit 0)
- severity: nit
- bucket: environment
- reproduced: yes, in r4
- seen_in_runs: [r3, r4]
- disposition: the walk skeleton ships without a created development database; not a library item
- suggested_fix: none

### F-r3-05
- task: T1
- label: maintainer-side friction evidence, not outside-adopter evidence
- symptom_verbatim: REDIRECT DETECTED: The URL redirects to a location that was not fetched automatically.
- anchor: transcript L7 and L8, retried at L9
- pages_read: [https://scrypath.hexdocs.pm/0.4.2/readme.html]
- attempts: 2
- outcome: resolved_by_guess
- grader: pass(t1, exit 0)
- severity: nit
- bucket: environment
- reproduced: yes, in r4; known from Phase 199 as N25
- seen_in_runs: [r3, r4]
- disposition: hexdocs.pm answers 301 to a package subdomain; the walker's fetch tool does not follow it and needs one more call; the Hex page and docs links already use the redirected host
- suggested_fix: none for the library

