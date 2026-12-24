defmodule Scrypath do
  @moduledoc """
  Scrypath is the runtime surface for **schema → sync → search**: you declare how records
  map into a Meilisearch index, enqueue or inline sync work, then query through the same
  Ecto-native boundaries your Phoenix or contexts already own.

  ## Read next

  - [guides/golden-path.md](guides/golden-path.md) — linear first hour from dependencies through a working `Scrypath.search/3`.
  - [guides/request-edge-search.md](guides/request-edge-search.md) — canonical request-edge contract for browser params, `Scrypath.QueryParams`, optional `Scrypath.Phoenix`, and context-owned `search/3`.
  - [guides/composing-real-app-search.md](guides/composing-real-app-search.md) — canonical real-app guide for reusable composition, metadata reflection, and `search_many/2` lowering.
  - [guides/sync-modes-and-visibility.md](guides/sync-modes-and-visibility.md) — canonical sync modes (`:inline`, `:oban`, `:manual`), eventual consistency, and operator lifecycle language.
  - [guides/overview.md](guides/overview.md) — a short recommended reading order; the HexDocs sidebar groups every guide by job.
  - [guides/common-mistakes.md](guides/common-mistakes.md) — evidence-led pitfalls when search and sync feel inconsistent.

  ## Entry points

  - **`sync_record/3`** (and batch variants) — write path and mode semantics; start from
    [guides/sync-modes-and-visibility.md](guides/sync-modes-and-visibility.md).
  - **`Scrypath.Composition`** — plain-data preset and scope composition before a
    context-owned `search/3` call; it resolves to canonical `{text, keyword_opts}`
    without creating a second runtime. Read
    [guides/composing-real-app-search.md](guides/composing-real-app-search.md).
  - **`Scrypath.Metadata`** — declaration-backed capability metadata plus resolved
    search state for honest controls; hosts render the UI, Scrypath only returns
    plain data. Read [guides/composing-real-app-search.md](guides/composing-real-app-search.md).
  - **`Scrypath.QueryParams`** — framework-light request-edge normalization before your
    context calls `search/3`; the full story lives in
    [guides/request-edge-search.md](guides/request-edge-search.md).
  - **`search/3`** — hydrated search on one schema; follow
    [guides/golden-path.md](guides/golden-path.md) for the first working call.
  - **`search_many/2`** — federated multi-schema search; composition rules live in
    [guides/composing-real-app-search.md](guides/composing-real-app-search.md) and [guides/multi-index-search.md](guides/multi-index-search.md).

  Keep request-edge casting in controllers, LiveViews, or other app-owned boundaries with
  `Scrypath.QueryParams`. If you are in Phoenix, `Scrypath.Phoenix` is optional glue for
  params, forms, and URL round-tripping only. Keep orchestration in your contexts, where
  `Scrypath.search/3` remains the canonical runtime entrypoint.

  Composition stays on that same side of the boundary: it prepares plain data for host
  contexts, but it does not move policy onto schemas, create schema-specific runtime verbs
  or generated UI, or solve tenant authz and related-data propagation for you.

  Metadata follows the same rule. Hosts may inspect declaration-backed capabilities plus
  resolved `applied`, `defaulted`, `fixed`, and `unsupported` state to render honest
  controls, but Scrypath does not generate those controls and still treats tenant policy,
  authorization, and related-data behavior as host-owned concerns.

  Use `use Scrypath` on your Ecto schema; declaration grammar and settings live on
  `Scrypath.Schema` — read that module instead of duplicating option tables here.

  ## Reflection helpers

  The initial public reflection surface is intentionally small:

  - `schema_config/1`
  - `schema_capabilities/1`
  - `schema_fields/1`
  - `schema_settings/1`
  - `schema_faceting/1`
  - `document_source/1`
  - `document_id_field/1`
  - `reflect_search/2`
  - `reflect_search_many/2`

  These functions keep reflection under `Scrypath.*` modules instead of generating
  schema-specific runtime verbs.

  ## Examples

      iex> config = Scrypath.schema_config(SearchablePost)
      iex> config.fields
      [:title, :body]

  See also **`search_within_facet/4`** in **`guides/faceted-search-with-phoenix-liveview.md`**
  for searching inside a facet bucket alongside `filter:` / `facet_filter:` composition.
  """

  defmacro __using__(opts) do
    quote do
      use Scrypath.Schema, unquote(opts)
    end
  end

  @spec schema_config(module()) :: map()
  def schema_config(schema_module) do
    Scrypath.Schema.Metadata.config(schema_module)
  end

  @doc """
  Returns declaration-backed search capability metadata for one schema.
  """
  @spec schema_capabilities(module()) :: map()
  def schema_capabilities(schema_module) do
    Scrypath.Metadata.schema_capabilities(schema_module)
  end

  @spec schema_fields(module()) :: [atom()]
  def schema_fields(schema_module) do
    Scrypath.Schema.Metadata.fields(schema_module)
  end

  @spec schema_settings(module()) :: map()
  def schema_settings(schema_module) do
    Scrypath.Schema.Metadata.settings(schema_module)
  end

  @doc """
  Returns normalized `faceting:` options for the schema, or `[]` when faceting is disabled.

  Shape when enabled is a keyword list with `:attributes`, `:max_values_per_facet`, and
  `:sort_facet_values_by`.
  """
  @spec schema_faceting(module()) :: keyword()
  def schema_faceting(schema_module) do
    Scrypath.Schema.Metadata.faceting(schema_module)
  end

  @spec document_source(module()) :: atom()
  def document_source(schema_module) do
    Scrypath.Projection.document_source(schema_module)
  end

  @spec document_id_field(module()) :: atom()
  def document_id_field(schema_module) do
    Scrypath.Schema.Metadata.document_id(schema_module)
  end

  @doc """
  Reflects one search-shaped criteria map or `Scrypath.Composition` result into
  declaration-backed `capabilities`, resolved call-state metadata, and explicit
  `host_owned` advisory fields.
  """
  @spec reflect_search(module(), map()) :: map()
  def reflect_search(schema_module, criteria_or_composition)
      when is_map(criteria_or_composition) do
    Scrypath.Metadata.reflect_search(schema_module, criteria_or_composition)
  end

  @doc """
  Reflects multi-search input or `Scrypath.Composition.compose_many/2` output into
  entry-scoped metadata without publishing a merged global capability surface.
  """
  @spec reflect_search_many(list() | map(), keyword()) :: map()
  def reflect_search_many(entries_or_composition, shared_opts \\ [])

  def reflect_search_many(entries_or_composition, shared_opts)
      when is_list(entries_or_composition) and is_list(shared_opts) do
    Scrypath.Metadata.reflect_search_many(entries_or_composition, shared_opts)
  end

  def reflect_search_many(%{} = composition, shared_opts) when is_list(shared_opts) do
    Scrypath.Metadata.reflect_search_many(composition, shared_opts)
  end

  @sync_public_ops_doc """
  Upserts or deletes search documents through the configured backend.

  On success, `{:ok, map}` includes at least **`:mode`** (for example `:inline`, `:oban`, or `:manual`)
  and **`:status`**:

  * **`:status` `:accepted`** — work was queued or accepted by the backend or queue layer; documents may
    not be queryable yet. This is normal for `:manual`, `:oban`, and sometimes `:inline` when no
    Meilisearch task wait applies. See [guides/sync-modes-and-visibility.md](guides/sync-modes-and-visibility.md).
  * **`:status` `:completed`** — the `:inline` path finished, including waiting for a terminal Meilisearch
    task when `sync_mode: :inline` and the backend returned a task handle.

  The map also carries **`:tasks`**: one task (or, under `:oban`, one queued job) per chunk of at
  most 1000 ids, in order; `:task` (or `:job`) is the last entry. Under `:manual`, check every entry in
  `:tasks`, because a successful last task does not prove earlier chunks succeeded. Chunks run in
  order and the call stops at the first failed chunk, returning its `{:error, reason}`; chunks already
  sent stay applied. See [guides/sync-modes-and-visibility.md](guides/sync-modes-and-visibility.md).

  **`:document_ids`** lists each id once, sorted by its string form (`[2, 10]` is reported as
  `[10, 2]`), for any number of ids. It does not follow the order of your input, so do not zip it
  with the records or ids you passed. **`:document_count`** is the number of distinct ids, and the
  sync telemetry span reports the same count on start and stop.

  Pitfalls when the database write “succeeded” but search lags: [guides/common-mistakes.md](guides/common-mistakes.md).

  Tagged `{:error, reason}` tuples may include `{:timeout, _}`, `{:task_failed, _}`,
  `{:invalid_options, _, _}`, and other operational heads. For user-facing copy,
  normalize them through your own application boundary instead of depending on internal helpers.
  """

  @doc @sync_public_ops_doc
  @spec sync_record(module(), struct() | map(), keyword()) :: {:ok, term()} | {:error, term()}
  def sync_record(schema_module, record, opts \\ []) do
    Scrypath.Sync.sync_record(schema_module, record, opts)
  end

  @doc @sync_public_ops_doc
  @spec sync_records(module(), [struct() | map()], keyword()) :: {:ok, term()} | {:error, term()}
  def sync_records(schema_module, records, opts \\ []) do
    Scrypath.Sync.sync_records(schema_module, records, opts)
  end

  @doc """
  Propagates sync updates for associated parent records when a child record changes.
  Uses the explicit `fan_outs:` metadata declared on the owning schema whose
  change fans out to target search documents.

  Returns `{:ok, Scrypath.Operations.Result.t()}` describing the applied synchronization work.

  The fan-out resolver receives a list of loaded owning-schema records in every sync mode.
  Under `sync_mode: :oban` the job carries document ids and the worker reloads the current
  records when it runs, skipping owners that no longer exist; see
  [guides/related-data-and-reindexing.md](guides/related-data-and-reindexing.md).
  """
  @spec sync_related(module(), struct() | [struct()], keyword()) ::
          {:ok, term()} | {:error, term()}
  def sync_related(schema_module, records, opts \\ []) do
    Scrypath.Sync.sync_related(schema_module, records, opts)
  end

  @doc @sync_public_ops_doc
  @spec delete_record(module(), struct() | map(), keyword()) :: {:ok, term()} | {:error, term()}
  def delete_record(schema_module, record, opts \\ []) do
    Scrypath.Sync.delete_record(schema_module, record, opts)
  end

  @doc @sync_public_ops_doc
  @spec delete_document(module(), term(), keyword()) :: {:ok, term()} | {:error, term()}
  def delete_document(schema_module, document_id, opts \\ []) do
    Scrypath.Sync.delete_document(schema_module, document_id, opts)
  end

  @doc @sync_public_ops_doc
  @spec delete_documents(module(), [term()], keyword()) :: {:ok, term()} | {:error, term()}
  def delete_documents(schema_module, document_ids, opts \\ []) do
    Scrypath.Sync.delete_documents(schema_module, document_ids, opts)
  end

  @doc """
  Primary hydrated search entry: validates options, resolves runtime config, and
  returns `{:ok, search_result}` or tagged `{:error, _}` failures from the
  configured backend. Work is wrapped in the public search telemetry span
  **`[:scrypath, :search]`** with stable, low-cardinality metadata.

  Full pipeline: see [guides/per-query-tuning-pipeline.md](guides/per-query-tuning-pipeline.md).

  Optional **`:per_query`** is an allowlisted keyword for Plane B Meilisearch search
  parameters on the v1.9 slice (for example `ranking_score_threshold`,
  `show_ranking_score`, and `show_ranking_score_details`); semantics and telemetry
  expectations are defined in
  [guides/per-query-tuning-pipeline.md](guides/per-query-tuning-pipeline.md).

  ## Result

  `{:ok, result}` holds `records` (your structs, in hit order), `hits` (the raw documents),
  `missing_ids` (matched ids whose rows could not be loaded) and `page`. The keys of `page`
  depend on the call: with a `page:` option they include `total_hits` and `total_pages`, and
  without it they are `estimated_total_hits`, `offset` and `limit`. See
  [What a search returns](guides/golden-path.md#what-a-search-returns).

  ## Errors vs raises

  * **`ArgumentError`** — some invalid shapes are rejected synchronously before
    backend dispatch.
  * **`{:error, reason}`** — operational failures, including backend errors and
    tuples such as `{:transport_failed, _}`, for callers that want to branch.

  `search!/3` raises `Scrypath.Search.Error` with the same `reason` instead of returning
  `{:error, _}`.
  """
  @spec search(module(), String.t(), keyword()) :: {:ok, term()} | {:error, term()}
  def search(schema_module, text, opts \\ []) do
    Scrypath.Search.search(schema_module, text, opts)
  end

  @doc """
  Like `search/3`, but returns the same hydrated search result payload or raises
  `Scrypath.Search.Error` when the non-bang API would return `{:error, _}`.
  """
  @spec search!(module(), String.t(), keyword()) :: term()
  def search!(schema_module, text, opts \\ []) do
    Scrypath.Search.search!(schema_module, text, opts)
  end

  @doc """
  Search facet values (type-ahead) for high-cardinality facets.

  Sends a request to the backend specifically optimized for searching within
  a single facet's values, rather than returning matching documents.

  ## Examples

      # Simple type-ahead for a "brand" facet
      {:ok, result} = Scrypath.search_facet_values(Product, "brand", "ni")

      # [{ "value": "Nike", "count": 120 }, { "value": "Nikon", "count": 42 }]
      result.hits

      # Use within a LiveView handle_event for dynamic suggestions
      def handle_event("search-brands", %{"value" => query}, socket) do
        {:ok, result} = Scrypath.search_facet_values(Product, "brand", query)
        {:noreply, assign(socket, :brand_suggestions, result.hits)}
      end

  ## Errors vs raises

  * **`ArgumentError`** — some invalid shapes are rejected synchronously.
  * **`{:error, reason}`** — operational failures, including backend errors.

  `search_facet_values!/4` raises `Scrypath.Search.Error` instead of returning
  `{:error, _}`.
  """
  @spec search_facet_values(module(), String.t(), String.t(), keyword()) ::
          {:ok, Scrypath.FacetSearchResult.t()} | {:error, term()}
  def search_facet_values(schema_module, facet_name, search_string, opts \\ []) do
    Scrypath.Search.search_facet_values(schema_module, facet_name, search_string, opts)
  end

  @doc """
  Like `search_facet_values/4`, but returns the struct payload or raises
  `Scrypath.Search.Error` when the non-bang API would return `{:error, _}`.
  """
  @spec search_facet_values!(module(), String.t(), String.t(), keyword()) ::
          Scrypath.FacetSearchResult.t()
  def search_facet_values!(schema_module, facet_name, search_string, opts \\ []) do
    Scrypath.Search.search_facet_values!(schema_module, facet_name, search_string, opts)
  end

  @doc """
  Full-text search scoped to a single facet bucket, **AND**-combined with any other
  `filter:`, `facet_filter:`, sort, and pagination options.

  `facet_bucket` is `{facet_attribute, value}` where `value` is either a scalar
  (one bucket) or a list interpreted as **OR** within that attribute, matching
  `facet_filter:` encoding. Passing the same attribute again under `facet_filter:`
  is rejected with `ArgumentError` — use `search/3` or keep only one source of truth.

  ## Errors vs raises

  * **`ArgumentError`** — structural misuse of the facet bucket or duplicate facet locks.
  * **`{:error, reason}`** — same operational `{:error, _}` family as `search/3`.

  `search_within_facet!/4` raises `Scrypath.Search.Error` when the non-bang call would
  return `{:error, _}`.
  """
  @spec search_within_facet(module(), String.t(), {atom(), term() | list()}, keyword()) ::
          {:ok, term()} | {:error, term()}
  def search_within_facet(schema_module, text, facet_bucket, opts \\ []) do
    Scrypath.Search.search_within_facet(schema_module, text, facet_bucket, opts)
  end

  @spec search_within_facet!(module(), String.t(), {atom(), term() | list()}, keyword()) ::
          term()
  def search_within_facet!(schema_module, text, facet_bucket, opts \\ []) do
    Scrypath.Search.search_within_facet!(schema_module, text, facet_bucket, opts)
  end

  @doc """
  Full pipeline: see [guides/per-query-tuning-pipeline.md](guides/per-query-tuning-pipeline.md).

  **`search_many/2`** merge rules for shared vs per-entry options, `:all` expansion,
  and federation payloads remain canonical in **`guides/multi-index-search.md`**.

  **`:per_query`** may appear on **shared** keywords and on each per-entry tuple; when
  both sides supply it, inner keys shallow-merge with entry bias — see
  [guides/per-query-tuning-pipeline.md](guides/per-query-tuning-pipeline.md).

  Federated search across multiple schemas.

  Entries mirror `search/3` tuples; optional **`federation_weight:`** tunes
  Meilisearch merge ordering for that row and requires a backend that implements
  `search_many/2`. Invalid weights use `{:invalid_options, {:federation_weight, _}}`;
  backends without native multi-search return
  `{:invalid_options, {:federation_merge_requires_native_search_many, %{backend: _}}}`.

  Successful responses are `{:ok, multi_search_result}` with per-schema search
  results. When the backend returns a flat federated `hits` list,
  `merge_hit_order` may be populated so callers can inspect merged ordering;
  otherwise `merge_hit_order` is `nil`.

  See also **`guides/multi-index-search.md`** § **Federation weights**.

  ## Errors vs raises

  * **`{:error, reason}`** — preflight and transport failures you should branch on
    (`{:invalid_options, _}`, `{:validation_failed, _, _}`, `{:transport_failed, _}`, …).
  * **`search_many!/2`** raises `Scrypath.Search.Error` with the same `reason` instead of
    returning `{:error, _}`.
  """
  @spec search_many(list(), keyword()) :: {:ok, term()} | {:error, term()}
  def search_many(entries, opts \\ []) do
    Scrypath.Search.search_many(entries, opts)
  end

  @doc """
  Like `search_many/2`, but returns `%Scrypath.MultiSearchResult{}` or raises
  `Scrypath.Search.Error` when the non-bang API would return `{:error, _}`.
  """
  @spec search_many!(list(), keyword()) :: term()
  def search_many!(entries, opts \\ []) do
    Scrypath.Search.search_many!(entries, opts)
  end

  @doc """
  Rebuilds documents in the live index from the database, one batch at a time.

  Backfill pages the schema's table, or the rows selected by the caller's
  **`:query`**, in primary-key order. It builds each batch's documents through
  the same loader that Oban sync uses, so declared **`preload:`** associations
  are loaded and a schema's **`search_records/2`** decides which rows in the
  batch are searchable.

  **`:batch_size`** sets the page size only. Each page is written to the backend
  in chunks of at most 1000 documents (and its removals in chunks of at most
  1000 ids), so `batch_size: 5000` makes five upsert calls per page. If a chunk
  fails, backfill stops and returns `{:error, reason}`. Later chunks and later
  pages are not sent.

  ## Result

  On success, backfill returns **`{:ok, result}`** where `result` is a map with:

    * **`index`** - the index the documents were written to
    * **`batches`** - the number of batches visited
    * **`documents`** - the number of documents upserted across all batches
    * **`removed`** - the number of document ids submitted for deletion across
      all batches (see "Removed documents")
    * **`mode`** - the `sync_mode` the backfill ran with
    * **`batch_results`** - one map per batch, in paging order

  Each **`batch_results`** entry has:

    * **`index`** - the index the batch was written to
    * **`documents`** - the number of documents upserted for the batch
    * **`removed`** - the number of ids from the batch submitted for deletion
    * **`last_primary_key`** - the primary key of the last row in the batch
      (see "Cursor shape")
    * **`tasks`** - every upsert chunk task for the batch, in order; `task` is
      the last of them. Always a list, and `[]` when the batch upserted nothing
    * **`task`** - the backend task for the batch's last upsert chunk; absent
      when the batch had no documents to upsert, for example when every row was
      omitted
    * **`delete_tasks`** - every delete chunk task for the ids counted in
      `removed`, in order; `delete_task` is the last of them. Always a list, and
      `[]` when the batch submitted no delete
    * **`delete_task`** - the backend task for the batch's last delete chunk;
      present only when the batch submitted a delete

  ## Batch tasks

  Both writes are accepted asynchronously by the backend. Backfill does not wait
  on **`task`** or **`delete_task`** in any `sync_mode`, so `documents` and
  `removed` count what was submitted, not what the backend has applied. A
  caller that needs the removals applied before continuing must follow
  **`delete_task`** as well as **`task`**.

  A batch written in several chunks has one task per chunk: more than 1000
  upserted documents or more than 1000 removed ids per page. A caller following
  a batch must follow every entry in **`tasks`** and **`delete_tasks`**, not
  only **`task`** and **`delete_task`**. `Scrypath.reindex/2` waits on every
  `tasks` and `delete_tasks` entry of every batch before cutover, and stops
  without swapping indexes if any of them fails.

  ## Cursor shape

  **`last_primary_key`** is the scalar key value for a single-column primary
  key, for example `7`. For a composite primary key it is a keyword list in
  primary-key order, for example `[org_id: 1, id: 7]`. Backfill pages on the
  full key, so every row in scope is visited exactly once.

  ## Removed documents

  For a schema that defines **`search_records/2`**, ids from a visited batch
  that the function does not return are deleted from the index and counted in
  **`removed`**. Only ids from rows the backfill visited are deleted. Documents
  for rows outside the visited scope, including rows deleted outside Scrypath,
  are never touched; use `reconcile_sync/2` for drift recovery. Schemas without
  `search_records/2` index every visited row, so `removed` stays `0`.
  """
  @spec backfill(module(), keyword()) :: {:ok, map()} | {:error, term()}
  def backfill(schema_module, opts \\ []) do
    Scrypath.Backfill.run(schema_module, opts)
  end

  @doc """
  Rebuilds a schema's index from your repo into a new index and, by default, swaps it in.

  The run builds `<live>__reindex` (or the index named by `target_index:`), applies the
  resolved settings, backfills every row the repo returns, and with `cutover?: true` (the
  default) swaps the new index with the live one. With `cutover?: false` it stops after the
  backfill and leaves the live index untouched. Without a live index and with cutover on, it
  first creates an empty live index keyed on `document_id`, so the first reindex works; searches
  return nothing until the swap.

  ## What a run deletes and creates

  At the start of a run it deletes a leftover, and only a leftover: the index must have the
  default `<live>__reindex` name (an index you name with `target_index:` is never deleted), the
  live index must already exist, and the leftover must be no newer than the live one. After a
  cutover that index holds the previous data, so copy it first if you keep it as a rollback
  copy. A deleted index cannot be recovered.

  To delete it, the run creates a short-lived empty claim index named
  `<live>__reindex__claim_<number>`. Only one run can create it, so two runs cannot delete each
  other's build. A crash, or a delete whose outcome is unknown, can leave a claim index behind;
  it is not removed automatically again, so delete it by hand.

  ## API key

  The key needs the actions `indexes.get`, `indexes.create`, `indexes.delete`, `indexes.swap`
  and `tasks.get`, plus the document and settings actions the backfill and settings steps use.
  Cutover needs a key whose index list is `*`: Meilisearch 1.15 does not show a swap task to a
  key limited to specific indexes, so the swap runs but waiting for it fails with
  `task_not_found`. A key limited to exact index names cannot create the claim index, so a
  leftover stays and the call refuses with `index_already_exists`.

  ## Before you promote a prepared index

  A `cutover?: false` run leaves a prepared index for you or for ScrypathOps to promote. The
  screen checks index age, pending and failed work and settings. It cannot tell a complete
  prepared index from a partial or empty one.

  - Promote only an index prepared by a `cutover?: false` run that returned `{:ok, _}`.
  - Do not promote while a swap may still be queued: after a reindex that timed out on the
    swap, after a promotion whose wait expired, or while a second operator may be promoting.
    Two processed swaps put the older data back.
  - After a run that returned an error, delete `<live>__reindex` before the next attempt. It
    can be partial or empty and is still offered for promotion.
  - On a fresh install, `cutover?: false` followed by `Scrypath.apply_settings/2` or a plain
    `Scrypath.reindex/2` creates a live index newer than the prepared one, and the next run can
    delete the prepared index. On a fresh install, run the first reindex with cutover on.

  See [Stuck reindex mid-cutover](drift-recovery.md#stuck-reindex-mid-cutover) and
  [Before you promote a prepared index](drift-recovery.md#before-you-promote-a-prepared-index)
  in the drift recovery guide.

  ## Result

      {:ok,
       %{
         live_index: name,
         target_index: name,
         settings_applied: true,
         batches: count,
         documents: count,
         omitted: count,
         cutover: true | false
       }}

  `omitted` counts records that `search_records/2` left out of the rebuilt index.

  ## Errors

  Errors from the backend and the task waits are returned unchanged, for example
  `{:error, {:task_failed, task}}`, `{:error, {:timeout, task}}`,
  `{:error, {:http_error, status, body}}` and `{:error, {:transport_error, exception}}`. A
  leftover the run may not delete returns `index_already_exists`. A run that returned an error
  leaves its target index behind.
  """
  @spec reindex(module(), keyword()) :: {:ok, map()} | {:error, term()}
  def reindex(schema_module, opts \\ []) do
    Scrypath.Reindex.run(schema_module, opts)
  end

  # The default per task wait in `apply_settings/2`. The 5,000 ms schema default is sized for
  # one document write; a settings task on a populated index takes longer.
  @apply_settings_timeout 60_000

  @doc """
  Applies a schema's index settings to its live Meilisearch index and waits until
  the server has finished.

  Run it before the first search, and again after you change `filterable:`,
  `sortable:`, `faceting:` or `settings:` on the schema. Meilisearch rejects a
  filter or sort on an attribute until the index settings list it, and syncing a
  record sends the document only.

  The call reads the live index. When the index does not exist, it creates it with
  the schema's `document_id` field as primary key and waits. It then sends the same
  resolved settings that `reindex/2` sends and waits for that task. Running it
  again is safe. It needs no repo and does not sync any document.

  Configuration is resolved as for sync and search: `config :scrypath, :defaults`
  applies and options passed to the call win. When neither of those, nor the repo's
  `:scrypath` config, sets `inline_timeout`, the call waits up to 60,000 ms for each
  task. A timeout does not cancel the task on the server.

  An API key needs the actions `indexes.get`, `indexes.create`, `settings.update`
  and `tasks.get`.

  ## Result

      {:ok, %{index: name, settings: settings, task: %{uid: uid, status: :succeeded}}}

  `settings` is the map sent to Meilisearch.

  ## Errors

  Errors from the HTTP client and the task wait are returned unchanged, for
  example `{:error, {:task_failed, task}}`, `{:error, {:timeout, task}}`,
  `{:error, {:http_error, status, body}}` and
  `{:error, {:transport_error, exception}}`. A backend other than
  `Scrypath.Meilisearch` returns
  `{:error, {:unsupported_operator_backend, backend}}`.
  """
  @spec apply_settings(module(), keyword()) :: {:ok, map()} | {:error, term()}
  def apply_settings(schema_module, opts \\ []) when is_list(opts) do
    config =
      opts
      |> Scrypath.Config.put_unless_configured(:inline_timeout, @apply_settings_timeout)
      |> Scrypath.Config.resolve!()

    case Scrypath.Config.fetch_backend!(config) do
      Scrypath.Meilisearch -> apply_live_settings(schema_module, config)
      backend -> {:error, {:unsupported_operator_backend, backend}}
    end
  end

  defp apply_live_settings(schema_module, config) do
    index = Scrypath.Meilisearch.index_name(schema_module, config)
    document_id = Scrypath.Schema.Metadata.document_id(schema_module)

    with {:ok, live} <-
           Scrypath.Meilisearch.ensure_live_index(schema_module, document_id, config),
         :ok <- await_index_creation(live, config),
         {:ok, %{settings: settings, task: task}} <-
           Scrypath.Meilisearch.apply_settings(schema_module, index, config),
         {:ok, task} <- Scrypath.Meilisearch.Tasks.wait_for_task(task, config) do
      {:ok,
       %{
         index: index,
         settings: Scrypath.Meilisearch.Settings.translate_settings(settings),
         task: Scrypath.Operations.Task.to_public_sync(task)
       }}
    end
  end

  defp await_index_creation(:present, _config), do: :ok

  defp await_index_creation(%{task: task}, config) do
    with {:ok, _task} <- Scrypath.Meilisearch.Tasks.wait_for_task(task, config), do: :ok
  end

  @doc """
  Returns a read-only diagnosis as `{outcome, json}` without starting the host application.

  Runtime options use the normal application and repo configuration precedence.
  `:observed_at`, `:environment` and `:format` control report metadata. Reads are
  independent observations of bounded retained history, not an atomic snapshot.
  The outcome is `:clear`, `:problem`, `:incomplete`, or `:error`; failures return
  a fixed JSON error without terminating the caller.
  """
  @spec diagnose(module(), keyword()) :: {:clear | :problem | :incomplete | :error, binary()}
  def diagnose(schema, opts \\ []) do
    if Keyword.keyword?(opts) and Keyword.get(opts, :format, "0.1") == "0.1" do
      {report_opts, collector_opts} = Keyword.split(opts, [:observed_at, :environment, :format])

      schema
      |> Scrypath.Operator.Diagnosis.collect_schema(collector_opts)
      |> Scrypath.Operator.Diagnosis.Report.encode(report_opts)
    else
      Scrypath.Operator.Diagnosis.Report.encode({:error, :invalid_invocation})
    end
  end

  @spec sync_status(module(), keyword()) ::
          {:ok, Scrypath.Operator.Status.t()} | {:error, term()}
  def sync_status(schema_module, opts \\ []) do
    Scrypath.Operator.sync_status(schema_module, opts)
  end

  @doc """
  Returns failed or retrying sync work rows for a schema.

  The rows are the newest failed Meilisearch tasks for the schema's index and, in
  `:oban` mode, the schema's retrying, cancelled and discarded jobs read from
  `oban_jobs` through the running Oban instance. An empty list means none were
  found at read time.

  ## Long task histories

  Meilisearch tasks are read one status at a time, and the list holds at most the
  newest 1,000 failed ones (`task_history_limit:` changes that limit, which applies
  to each status). A long run of successful or cancelled tasks therefore never
  hides a failure, and a long history is not an error. The plain list carries no
  flag: an empty plain list means no failed task was found and the failed tasks
  were read in full, within what Meilisearch still retains. Use
  `reason_class_counts: true` to learn whether anything was left out.

  A key that cannot see the index's task history returns
  `{:error, {:task_history_not_visible, %{index_uid: uid}}}` instead of an empty
  list.

  ## Queue observation

  In `:oban` mode the plain list is returned only when the queue was read.
  Otherwise the call returns `{:error, {:oban_queue_not_observed, reason}}`, even
  if Meilisearch has failed tasks; `reason` is `:no_running_instance`,
  `:unsupported_engine` or `:oban_not_available`. A queue read that was tried and
  failed returns `{:error, {:oban_queue_read_failed, info}}`. `:inline` and
  `:manual` mode never read the queue and are not affected.

  ## Reason class rollups

  Pass **`reason_class_counts: true`** in operator options (alongside runtime
  config) to receive **`{:ok, %Scrypath.Operator.FailedSyncWorkInspection{}}`**
  with **`entries`** (the row list) and **`counts`** — a
  **`%Scrypath.Operator.ReasonClassCounts{}`** with dense per-class frequencies.
  The default remains **`{:ok, [FailedWork.t()]}`** when this option is omitted.

  Use this form when you need the Meilisearch rows although the queue was not
  read, or need to know what was cut. Its **`backend`** map carries `truncated?`
  (older tasks of some status were not read, which is normal on a busy index) and
  `truncated_lists` (`[:failed]` when older failed tasks were left out, otherwise
  `[]`). Its **`queue`** map carries `observed?`, `not_observed_reason`,
  `truncated?` and `truncated_lists`.
  """
  @spec failed_sync_work(module(), keyword()) ::
          {:ok, [Scrypath.Operator.FailedWork.t()]}
          | {:ok, Scrypath.Operator.FailedSyncWorkInspection.t()}
          | {:error, term()}
  def failed_sync_work(schema_module, opts \\ []) do
    Scrypath.Operator.failed_sync_work(schema_module, opts)
  end

  @spec retry_sync_work(
          Scrypath.Operator.FailedWork.t() | Scrypath.Operator.RecoveryAction.t(),
          keyword()
        ) ::
          {:ok, map()} | {:error, term()}
  def retry_sync_work(work_or_action, opts \\ []) do
    Scrypath.Operator.retry_sync_work(work_or_action, opts)
  end

  @doc """
  Report-first reconciliation for a schema (sync visibility, failed work, drift
  signals, and suggested recovery actions). A long task history does not fail the
  report; `status.backend` says when it was cut (see `sync_status/2` results in
  `Scrypath.Operator.Status`).

  ## Index contract drift

  Pass **`include_index_contract_drift: true`** alongside runtime options to
  attach a read-only `%Scrypath.Operator.IndexContractDrift.Report{}` on
  **`index_contract_drift`**. This performs an extra Meilisearch **`get_settings`**
  read using the same builder as `index_contract_drift/2`. Omit the flag (default)
  to avoid that latency and live dependency.
  """
  @spec reconcile_sync(module(), keyword()) ::
          {:ok, Scrypath.Operator.Reconcile.t()} | {:error, term()} | {:ok, map()}
  def reconcile_sync(schema_module, opts \\ []) do
    Scrypath.Operator.reconcile_sync(schema_module, opts)
  end

  @doc """
  Read-only **index contract drift** report for a searchable schema.

  Compares declared schema metadata and resolved settings against a single live
  Meilisearch `GET /indexes/{uid}/settings` snapshot. This is a **report-first**
  operator surface: it does not enqueue work, mutate indexes, or imply recovery
  actions. It is **not** the same signal family as `reconcile_sync/2`'s
  `drift_signals`, which reflects sync queue and reindex posture.

  See `include_index_contract_drift: true` on `reconcile_sync/2` when you want the
  same report attached to a reconcile tuple (adds one `get_settings` read).
  """
  @spec index_contract_drift(module(), keyword()) ::
          {:ok, Scrypath.Operator.IndexContractDrift.Report.t()} | {:error, term()}
  def index_contract_drift(schema_module, opts \\ []) do
    Scrypath.Operator.index_contract_drift(schema_module, opts)
  end
end
