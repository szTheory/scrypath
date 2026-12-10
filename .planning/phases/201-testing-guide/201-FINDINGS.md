# Phase 201 findings: what happened to each walk finding

Label: maintainer-side friction evidence, not outside-adopter evidence

The ranked list comes from `.planning/research/v1.50-walk/HANDOFF-201.md` (ordinal: severity, then seen in both runs, then earlier task, then cheaper fix). This page records what Phase 201 did with each item, which test pins it and which sentinel phrase the published-page check reads. Whether the fixes help a reader is judged by the rerun in Plan 201-02, not here.

## Ranked list and disposition

| rank | id | what was done | where | test that pins it | sentinel (page) |
| --- | --- | --- | --- | --- | --- |
| 1 | F-01 | Added "Configure the Oban path" to the sync guide: one config block (`sync_mode`, `oban_queue`, `repo`, the matching Oban `queues:`; `oban:` defaults to `Oban`), the real error text, a note that the queue has no default name. Reworded "drain the `:scrypath` queue" to the queue set as `oban_queue:`. Pointer from the `Scrypath.Oban` moduledoc and the golden-path Oban bullet. | `guides/sync-modes-and-visibility.md`, `guides/golden-path.md`, `lib/scrypath/oban.ex` (doc text only) | `test/release/walk_doc_fixes_contract_test.exs`: the config fence resolves, its queue is under `queues:`, the guide quotes the error the code raises | "Oban only runs queues it lists" (`sync-modes-and-visibility.html`), "is required and has no default name" (`Scrypath.Oban.html`) |
| 2 | F-02 | Wrote the testing guide with only what exists: `req_options` with `plug:` and `retry:`, `Req.Test`, Oban `testing: :manual`, the Ecto sandbox, the error path, one live smoke test. The support promise is one boxed sentence. | `guides/testing-your-app.md` | `test/release/testing_guide_run_test.exs` (the guide's tests run offline, with planted failures) and `test/release/testing_guide_contract_test.exs` (worker names and job argument keys, both ways) | "Scrypath ships no test backend or fake" (`testing-your-app.html`) and seven more, one per section |
| 3 | F-03 | Added "What a search returns" to the golden path (the four fields, the paging keys, and the fact that `page` drops keys Meilisearch did not return) and a short `## Result` to the `Scrypath.search/3` doc. `Scrypath.SearchResult` stays hidden. | `guides/golden-path.md`, `guides/phoenix-liveview.md`, `lib/scrypath.ex` (doc text only) | `test/release/walk_doc_fixes_contract_test.exs`: every key a `page` map can hold is named, every documented field exists in the struct | "A key Meilisearch did not return is not in the map" (`golden-path.html`), "matched ids whose rows could not be loaded" (`Scrypath.html`) |
| 4 | F-04 | Added "Sort order and relevance" to the relevance guide (a `ranking_rules` fence starting with `:sort`) and one sentence with a link under the golden-path search block. | `guides/relevance-tuning.md`, `guides/golden-path.md` | `test/release/walk_doc_fixes_contract_test.exs`: the fence starts with `:sort`, keeps all six rules, passes the settings check, and the golden path links it | "orders hits only after relevance" (`golden-path.html`), "on a search does not override relevance" (`relevance-tuning.html`) |
| 5 | F-05 | Said in "Shared Runtime Options" that the operator tasks read the Meilisearch URL and key from `config :scrypath, :defaults`, that a flag overrides for one run, and that a flag lands in shell history and the process list. Added the `--meilisearch-api-key` switch to the option list. | `guides/operator-mix-tasks.md` | `test/release/walk_doc_fixes_contract_test.exs`: config supplies the key and a flag wins | "a flag lands in your shell history and the process list" (`operator-mix-tasks.html`) |
| apart | F-06 | Not a Phase 201 item. It is a limit of what the walk can show: with only a scoped key a walker cannot list the key's actions, so "no wildcard permission" is inferred from the documented action list. Recorded in the walk's blind spots. | none | none | none |

No library behavior changed. The lib edits are `@moduledoc` and `@doc` text in two files, and the compiled code is compared with 0.4.1 in `201-RELEASE.md`.

## Not small, for the maintainer

These are the items the handoff marks "not small" (they touch the public surface or `lib/`), and what became of them.

1. **F-02 is answered, not left open.** The guide teaches the real seam (`req_options` with `plug:`), says in plain words that Scrypath ships no test backend or fake, and names no future seam. It points to `guides/outside-adopter-intake.md` for an adopter who needs more. Answer to the handoff's question ("should the testing guide describe a supported adopter seam as a future item?"): no. A future promise in shipped docs is a promise. This does mean that documenting `req_options`, the two worker names and three job arguments is a small new support promise; it is stated once, pinned by a test, and repeated in the release decision message of Plan 201-02, where the maintainer can say no before anything is published.
2. **Documenting the result fields supports them.** "What a search returns" names `records`, `hits`, `missing_ids` and `page`. The golden path already used them, so this is documentation of existing behavior, but it makes them supported. `raw` and `query` stay undocumented on purpose.
3. **Optional, needs the maintainer's yes, not made here:** a message-only change so the missing-queue error names the config key and says the queue must also appear under Oban's `queues:`. It is a change in `lib/`, so it would update the guide's quote and the pin. Without it, the guide carries the fix.

## Adjacent gaps not taken

- An option reference page. `Scrypath.Config` and `Scrypath.Options` are internal modules, so options such as `oban_queue`, `req_options` and `inline_timeout` are findable only in guide prose. Both walkers opened `Scrypath.Config` first. Not small; a candidate for a later milestone.
- Un-hiding `Scrypath.SearchResult` (it would become a semver-stable page) and a real return type for `Scrypath.search/3`, which is specced `{:ok, term()}`.
- The wording "six default ranking rules" against newer Meilisearch names for the rules. Not checked against the pinned server version.
- A one-line "setting up Oban?" pointer in the `Scrypath.Config` moduledoc. Skipped to keep the lib edits to the two modules the fixes name.
- Highlight and crop support (needs the maintainer's yes; not asked).
