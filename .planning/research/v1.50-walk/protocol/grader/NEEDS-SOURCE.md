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
