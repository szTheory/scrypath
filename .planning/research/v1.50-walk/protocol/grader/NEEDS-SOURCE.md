# Facts the reference solutions needed beyond the scrypath 0.4.1 pages

Label: maintainer-side friction evidence, not outside-adopter evidence

Method note: no subagent runtime was available to the executor, so the reference solutions were written by the executor itself,
following the rule given for the fresh reference author: it read only the published HexDocs pages for scrypath 0.4.1
(fetched with curl from https://hexdocs.pm/scrypath/0.4.1/) and official Phoenix, Ecto and Meilisearch documentation, and it read
no library source and no guide file from the repository. This is weaker than an independent author (the executor also wrote the
tasks and the grader), and the Phase 200 record says so wherever it matters.

## T1

None. Everything T1 needed is on the Golden path page (dependency line, `use Scrypath` options, `config :scrypath, :defaults`,
the scoped-key action list, and `Scrypath.apply_settings/2`).

Observations that are not gaps but are worth keeping:
- The page shows `timestamps()`; the skeleton uses `timestamps(type: :utc_datetime_usec)` and the settings step still made
  `inserted_at` sortable.
- The environment variable names in the docs are SCRYPATH_MEILISEARCH_URL and SCRYPATH_MEILISEARCH_API_KEY; the walk's task texts
  fix MEILISEARCH_URL and MEILISEARCH_API_KEY, so the reference maps them in config/runtime.exs.

## T2 to T7 (added with the full grader)

- T2: nothing beyond the Golden path page; the scoped-key action list is on it.
- T3: the plain-function wrapper needs `Scrypath.sync_record/3`, `Scrypath.delete_record/3` and `Scrypath.search/3` with
  `filter:`, `sort:` and `page:` options, all on the Golden path and the Search pages. The facet-values callback is not needed.
- T4: the docs describe `sync_mode: :oban` but the reference learned from the runtime error "oban_queue is required when
  sync_mode is :oban" that `oban_queue:` must be given too, and that the queue must be listed in the Oban config. A walker
  who reads only the sync-modes page may hit the same error; this is a candidate documentation gap, not a grader defect.
  Oban's own installation docs say its migration must be at the version the installed Oban requires (the reference uses the
  default `Oban.Migration.up()`).
- T5: the reference replaces the backend through the documented `Scrypath.Backend` behaviour (name, index_name,
  upsert_documents, delete_documents, search, search_facet_values and optional search_many). The page does not say which
  callbacks are required at compile time, so the reference stubbed the facet-values callback after a compiler warning.
- T6: pagination result shape (`result.page` with `total_hits` and `total_pages`) is read from the Search page.
- T7: `Scrypath.failed_sync_work/2` and `Scrypath.backfill/2` are on the Operations pages. `walk-incident` plants one
  failed task with an invalid document id, a technique taken from the library's own operator verification test.
