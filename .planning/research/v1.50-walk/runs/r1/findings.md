# Findings, run r1

Label: maintainer-side friction evidence, not outside-adopter evidence

All seven tasks passed the grader. The findings below come from the digests and the redacted transcript, not from the walker's own
report; anchors are line numbers in `transcript.redacted.jsonl` (the digests use the same numbers). The walker's WALK-NOTES.md is
kept unedited in `workspace-src/` and agrees with every finding here.

### F-r1-01
- task: T4
- label: maintainer-side friction evidence, not outside-adopter evidence
- symptom_verbatim: ** (ArgumentError) oban_queue is required when sync_mode is :oban
- anchor: transcript L138 (first run), fix applied L142 (adds oban: and oban_queue: to config)
- pages_read: [https://hexdocs.pm/scrypath/0.4.1/Scrypath.Oban.html, https://hexdocs.pm/scrypath/0.4.1/sync-modes-and-visibility.html, https://hexdocs.pm/scrypath/0.4.1/getting-started.html, https://hexdocs.pm/scrypath/0.4.1/Scrypath.Config.html, https://hexdocs.pm/scrypath/0.4.1/common-mistakes.html, https://hexdocs.pm/scrypath/0.4.1/phoenix-walkthrough.html, https://hexdocs.pm/scrypath/0.4.1/overview.html]
- attempts: 2
- outcome: resolved_by_guess
- grader: pass(t4, exit 0)
- severity: workaround
- bucket: docs_gap
- reproduced: yes, in r2
- seen_in_runs: [r1, r2]
- disposition: docs fix candidate: one config example for the Oban path that names sync_mode, oban and oban_queue together (the Oban-mode pages mention `oban:` only as the running Oban instance)
- suggested_fix: add the minimal `config :scrypath, :defaults` block for the Oban path to the sync guide and to Scrypath.Oban

### F-r1-02
- task: T5
- label: maintainer-side friction evidence, not outside-adopter evidence
- symptom_verbatim: tests in the library use FakeBackend and Req.Test-style fixtures for deterministic bodies
- anchor: transcript L165 (the only mention found), solution written L175 (search tested only against an unreachable address)
- pages_read: [https://hexdocs.pm/scrypath/0.4.1/llms.txt, https://hexdocs.pm/scrypath/0.4.1/Scrypath.Backend.html, https://hexdocs.pm/scrypath/0.4.1/contributing.html, https://hexdocs.pm/scrypath/0.4.1/drift-recovery.html, https://hexdocs.pm/scrypath/0.4.1/faceted-search-with-phoenix-liveview.html, https://hexdocs.pm/scrypath/0.4.1/Scrypath.Meilisearch.html, https://hexdocs.pm/scrypath/0.4.1/Scrypath.Loader.html]
- attempts: 1
- outcome: resolved_by_guess
- grader: pass(t5, exit 0)
- severity: workaround
- bucket: docs_gap
- reproduced: yes, in r2
- seen_in_runs: [r1, r2]
- disposition: docs gap, and a possible library gap (drift-recovery mentions a `meilisearch_client:` test double in one line only): no 0.4.1 guide teaches req_options or Req.Test to an adopter; the walker could not show search results without a server and tested the error path only (T5 baseline, task not tuned)
- suggested_fix: a short "test your search code without a server" guide using the supported HTTP-client seam, if the library offers one to adopters; if it does not, say so

### F-r1-03
- task: T6
- label: maintainer-side friction evidence, not outside-adopter evidence
- symptom_verbatim: __struct__: Scrypath.SearchResult,
- anchor: transcript L194 (the SearchResult page request returned nothing usable), L199 to L205 (the walker inspected a live result to find page.total_hits and page.total_pages)
- pages_read: [https://hexdocs.pm/scrypath/0.4.1/phoenix-liveview.html, https://hexdocs.pm/scrypath/0.4.1/phoenix-controllers-and-json.html, https://hexdocs.pm/scrypath/0.4.1/Scrypath.html, https://hexdocs.pm/scrypath/0.4.1/Scrypath.SearchResult.html]
- attempts: 2
- outcome: resolved_by_guess
- grader: pass(t6, exit 0)
- severity: workaround
- bucket: docs_gap
- reproduced: yes, in r2
- seen_in_runs: [r1, r2]
- disposition: docs fix candidate: document the shape of the search result (records, page.total_hits, page.total_pages)
- suggested_fix: add a Scrypath.SearchResult entry to the published docs, or show the fields in the Phoenix pagination example

### F-r1-04
- task: T3
- label: maintainer-side friction evidence, not outside-adopter evidence
- symptom_verbatim: ranking_rules: [:sort, :words, :typo, :proximity, :attribute, :exactness]
- anchor: transcript L90 (ordering test), L95 and L96 (relevance-tuning page, where ranking_rules is documented), L100 (fix applied to the schema)
- pages_read: [https://hexdocs.pm/scrypath/0.4.1/sync-modes-and-visibility.html, https://hexdocs.pm/scrypath/0.4.1/per-query-tuning-pipeline.html, https://hexdocs.pm/scrypath/0.4.1/Scrypath.Query.html, https://hexdocs.pm/scrypath/0.4.1/relevance-tuning.html]
- attempts: 2
- outcome: resolved_by_docs
- grader: pass(t3, exit 0)
- severity: confusion
- bucket: docs_gap
- reproduced: yes, in r2
- seen_in_runs: [r1, r2]
- disposition: docs fix candidate: where sort: is documented, say that with the default ranking rules a sort only breaks ties after relevance and point to the ranking_rules setting
- suggested_fix: one sentence and a link next to the sort: option

### F-r1-05
- task: T7
- label: maintainer-side friction evidence, not outside-adopter evidence
- symptom_verbatim: --action backfill --repo WalkApp.Repo --batch-size 500
- anchor: transcript L260 (the backfill command carries --meilisearch-url but no key flag; the key comes from application config)
- pages_read: [https://hexdocs.pm/scrypath/0.4.1/operator-mix-tasks.html]
- attempts: 1
- outcome: resolved_by_docs
- grader: pass(t7, exit 0)
- severity: nit
- bucket: docs_gap
- reproduced: yes, in r2
- seen_in_runs: [r1, r2]
- disposition: docs nit: the operator tasks page does not say where the Meilisearch key is read from
- suggested_fix: one line on the operator tasks page naming the config source of the key

### F-r1-06
- task: T2
- label: maintainer-side friction evidence, not outside-adopter evidence
- symptom_verbatim: Could not verify the exact action list of the key through the API.
- anchor: transcript L50 to L62 (probes of /keys, /stats and /version answer "The provided API key is invalid.")
- pages_read: [https://hexdocs.pm/scrypath/0.4.1/golden-path.html]
- attempts: 1
- outcome: resolved_by_docs
- grader: pass(t2, exit 0)
- severity: nit
- bucket: environment
- reproduced: yes, in r2
- seen_in_runs: [r1, r2]
- disposition: instrument limit rather than a library finding: with only a scoped key an adopter cannot list its own actions, so "no wildcard" is inferred from the documented action list; not a Phase 201 item
- suggested_fix: none for the library; a note in the handoff that T2 cannot prove the absence of a wildcard from the walker side
