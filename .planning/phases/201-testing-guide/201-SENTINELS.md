# Phase 201 sentinel phrases

One plain-word phrase per guide section and per documentation fix. Plan 201-02 checks each one on the published 0.4.2 pages. Each phrase sits in one text node of its built page, is absent from the same source file at the tag `scrypath-v0.4.1` (so a page that has it is new), and is copied into a contract test that guards the source (`test/release/testing_guide_contract_test.exs` for the guide, `test/release/walk_doc_fixes_contract_test.exs` for the fixes).

Format: `sentinel: <built page file> | <source path> | <phrase>`

Guide sections (what it covers and promises, setup, the stub, inline sync, Oban sync, processes and async, one live smoke test, limits and where to ask):

sentinel: testing-your-app.html | guides/testing-your-app.md | Scrypath ships no test backend or fake
sentinel: testing-your-app.html | guides/testing-your-app.md | Point Scrypath at a host that cannot resolve and route its HTTP calls to a stub
sentinel: testing-your-app.html | guides/testing-your-app.md | Raise on a route you did not stub
sentinel: testing-your-app.html | guides/testing-your-app.md | a failed sync leaves the saved row and returns
sentinel: testing-your-app.html | guides/testing-your-app.md | the job is stored and nothing runs it
sentinel: testing-your-app.html | guides/testing-your-app.md | a stub registered there belongs to a different process than the test
sentinel: testing-your-app.html | guides/testing-your-app.md | So keep one test that talks to a real server
sentinel: testing-your-app.html | guides/testing-your-app.md | That page collects what adopters need and promises nothing

Documentation fixes (Oban configuration twice, the module doc pointer, sort after relevance, the result shape twice, the sort and relevance section, the operator key source):

sentinel: sync-modes-and-visibility.html | guides/sync-modes-and-visibility.md | Oban only runs queues it lists
sentinel: sync-modes-and-visibility.html | guides/sync-modes-and-visibility.md | drain the queue you set as
sentinel: Scrypath.Oban.html | lib/scrypath/oban.ex | is required and has no default name
sentinel: golden-path.html | guides/golden-path.md | orders hits only after relevance
sentinel: golden-path.html | guides/golden-path.md | A key Meilisearch did not return is not in the map
sentinel: Scrypath.html | lib/scrypath.ex | matched ids whose rows could not be loaded
sentinel: relevance-tuning.html | guides/relevance-tuning.md | on a search does not override relevance
sentinel: operator-mix-tasks.html | guides/operator-mix-tasks.md | a flag lands in your shell history and the process list
