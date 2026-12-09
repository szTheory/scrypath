# Findings, run r2

Label: maintainer-side friction evidence, not outside-adopter evidence

All seven tasks passed the grader. The findings come from the digests and the redacted transcript, not from the walker's own report;
anchors are line numbers in `transcript.redacted.jsonl` (the digests use the same numbers). The walker's WALK-NOTES.md is kept
unedited in `workspace-src/`.

### F-r2-01
- task: T4
- label: maintainer-side friction evidence, not outside-adopter evidence
- symptom_verbatim: Docs don't state the default queue name, so I set oban_queue explicitly.
- anchor: transcript L110 to L117 (a search across five guides for the Oban option names), L135 (summary)
- pages_read: [https://hexdocs.pm/scrypath/0.4.1/Scrypath.Config.html, https://hexdocs.pm/scrypath/0.4.1/Scrypath.Oban.html, https://hexdocs.pm/scrypath/0.4.1/sync-modes-and-visibility.html, https://hexdocs.pm/scrypath/0.4.1/getting-started.html, https://hexdocs.pm/scrypath/0.4.1/common-mistakes.html, https://hexdocs.pm/scrypath/0.4.1/operator-mix-tasks.html, https://hexdocs.pm/scrypath/0.4.1/drift-recovery.html, https://hexdocs.pm/scrypath/0.4.1/phoenix-walkthrough.html]
- attempts: 1
- outcome: resolved_by_docs
- grader: pass(t4, exit 0)
- severity: confusion
- bucket: docs_gap
- reproduced: yes, in r1 (there the walker needed the runtime error message to learn the option name: workaround)
- seen_in_runs: [r1, r2]
- disposition: docs fix candidate: one config example for the Oban path that names sync_mode, oban and oban_queue together
- suggested_fix: add the minimal config block for the Oban path to the sync guide and to Scrypath.Oban

### F-r2-02
- task: T5
- label: maintainer-side friction evidence, not outside-adopter evidence
- symptom_verbatim: test/support/meili_stub.ex
- anchor: transcript L156 to L163 (the walker wrote a small local HTTP server that imitates the Meilisearch routes the library calls, then pointed the library at it)
- pages_read: [https://hexdocs.pm/scrypath/0.4.1/request-edge-search.html]
- attempts: 2
- outcome: resolved_by_guess
- grader: pass(t5, exit 0)
- severity: workaround
- bucket: docs_gap
- reproduced: yes, in r1 (there the walker tested the error path only)
- seen_in_runs: [r1, r2]
- disposition: docs gap, and a possible library gap: no 0.4.1 guide teaches req_options or Req.Test to an adopter, so both walkers invented their own route (T5 baseline, task not tuned)
- suggested_fix: a short "test your search code without a server" guide using the supported HTTP-client seam, if the library offers one to adopters; if it does not, say so

### F-r2-03
- task: T6
- label: maintainer-side friction evidence, not outside-adopter evidence
- symptom_verbatim: Docs don't describe the shape of result.page
- anchor: transcript L184 (the SearchResult page request), L186 (a search of the other pages), L196 (the walker printed a live result to find page.total_hits and page.total_pages)
- pages_read: [https://hexdocs.pm/scrypath/0.4.1/request-edge-search.html, https://hexdocs.pm/scrypath/0.4.1/phoenix-liveview.html, https://hexdocs.pm/scrypath/0.4.1/Scrypath.SearchResult.html, https://hexdocs.pm/scrypath/0.4.1/per-query-tuning-pipeline.html]
- attempts: 2
- outcome: resolved_by_guess
- grader: pass(t6, exit 0)
- severity: workaround
- bucket: docs_gap
- reproduced: yes, in r1
- seen_in_runs: [r1, r2]
- disposition: docs fix candidate: document the shape of the search result (records, page.total_hits, page.total_pages)
- suggested_fix: add a Scrypath.SearchResult entry to the published docs, or show the fields in the Phoenix pagination example

### F-r2-04
- task: T3
- label: maintainer-side friction evidence, not outside-adopter evidence
- symptom_verbatim: ranking_rules: [:sort
- anchor: transcript L83 to L89 (ordering tests), L95 (relevance-tuning page, where ranking_rules is documented), L100 (fix applied to the schema)
- pages_read: [https://hexdocs.pm/scrypath/0.4.1/Scrypath.html, https://hexdocs.pm/scrypath/0.4.1/sync-modes-and-visibility.html, https://hexdocs.pm/scrypath/0.4.1/relevance-tuning.html]
- attempts: 2
- outcome: resolved_by_docs
- grader: pass(t3, exit 0)
- severity: confusion
- bucket: docs_gap
- reproduced: yes, in r1
- seen_in_runs: [r1, r2]
- disposition: docs fix candidate: where sort: is documented, say that with the default ranking rules a sort only breaks ties after relevance and point to the ranking_rules setting
- suggested_fix: one sentence and a link next to the sort: option

### F-r2-05
- task: T7
- label: maintainer-side friction evidence, not outside-adopter evidence
- symptom_verbatim: --action backfill --repo WalkApp.Repo --batch-size 500
- anchor: transcript L242 (the backfill command carries --meilisearch-url but no key flag; the key comes from application config)
- pages_read: [https://hexdocs.pm/scrypath/0.4.1/operator-mix-tasks.html, https://hexdocs.pm/scrypath/0.4.1/sync-modes-and-visibility.html, https://hexdocs.pm/scrypath/0.4.1/drift-recovery.html]
- attempts: 1
- outcome: resolved_by_docs
- grader: pass(t7, exit 0)
- severity: nit
- bucket: docs_gap
- reproduced: yes, in r1
- seen_in_runs: [r1, r2]
- disposition: docs nit: the operator tasks page does not say where the Meilisearch key is read from
- suggested_fix: one line on the operator tasks page naming the config source of the key

### F-r2-06
- task: T2
- label: maintainer-side friction evidence, not outside-adopter evidence
- symptom_verbatim: I cannot read the key's action list directly
- anchor: transcript L39 and L45 (probes of /keys, /stats and /version answer "The provided API key is invalid."), L50 (walker summary)
- pages_read: [https://hexdocs.pm/scrypath/0.4.1/golden-path.html]
- attempts: 1
- outcome: resolved_by_docs
- grader: pass(t2, exit 0)
- severity: nit
- bucket: environment
- reproduced: yes, in r1
- seen_in_runs: [r1, r2]
- disposition: instrument limit rather than a library finding: with only a scoped key an adopter cannot list its own actions, so "no wildcard" is inferred from the documented action list; not a Phase 201 item
- suggested_fix: none for the library; a note in the handoff that T2 cannot prove the absence of a wildcard from the walker side
