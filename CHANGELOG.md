# Changelog

All notable changes to this project will be documented in this file.

Release Please manages versioned entries after this baseline.

## [0.4.4](https://github.com/szTheory/scrypath/compare/scrypath-v0.4.3...scrypath-v0.4.4) (2026-12-25)


### Features

* **operator:** collect bounded diagnosis evidence and define the report contract ([#244](https://github.com/szTheory/scrypath/issues/244)) ([1b51178](https://github.com/szTheory/scrypath/commit/1b51178a22b2184c2999606d9fe020b2c38250a4))
* **operator:** diagnose one schema from Mix or a deployed host and align Ops health ([4906310](https://github.com/szTheory/scrypath/commit/4906310ae5da443af75cca5e98f2d5b27f64f751))


### Bug Fixes

* **review:** verify the visible theme selection in compact navigation ([6c9ce7f](https://github.com/szTheory/scrypath/commit/6c9ce7faa509d518862495acb1f9d70061338d30))

## [0.4.3](https://github.com/szTheory/scrypath/compare/scrypath-v0.4.2...scrypath-v0.4.3) (2026-12-24)


### Features

* **ops-ui:** give each Search health row one progress line ([#236](https://github.com/szTheory/scrypath/issues/236)) ([12289c7](https://github.com/szTheory/scrypath/commit/12289c7196a96a70604d5f5dddafd5acf28f0a8b))
* **ops-ui:** move the shell's quick controls into navigation ([#238](https://github.com/szTheory/scrypath/issues/238)) ([05820d9](https://github.com/szTheory/scrypath/commit/05820d923ac39fd1b634f0370334a2b7e9fde8d6))
* **ops-ui:** put Search health and the JOB-03 flow in the operator's language ([#235](https://github.com/szTheory/scrypath/issues/235)) ([2185a4e](https://github.com/szTheory/scrypath/commit/2185a4e9b7b211981f6397e2f0fb219d5ef84ea6))


### Bug Fixes

* **ops-ui:** flatten recovery verdicts, list flow steps, speed up the catalog ([#229](https://github.com/szTheory/scrypath/issues/229)) ([8ce997a](https://github.com/szTheory/scrypath/commit/8ce997a95c90684ab3c0b686a68ed567b374b6cd))
* **ops-ui:** keep the sidebar at laptop widths and compact the shell chrome ([#232](https://github.com/szTheory/scrypath/issues/232)) ([bda29b9](https://github.com/szTheory/scrypath/commit/bda29b9100b29fb2a02d76fd9a8e4e83257c1cfc))
* **ops-ui:** mark selection with the fill, not a one-sided bar ([#233](https://github.com/szTheory/scrypath/issues/233)) ([d32b63a](https://github.com/szTheory/scrypath/commit/d32b63a96e250ded19637077587e009ccf818609))
* **storybook:** give screen and flow stories a laptop-shaped frame ([#231](https://github.com/szTheory/scrypath/issues/231)) ([9df637a](https://github.com/szTheory/scrypath/commit/9df637a18970a4391c3b14765b3c024b7cd0cdee))

## [0.4.2](https://github.com/szTheory/scrypath/compare/scrypath-v0.4.1...scrypath-v0.4.2) (2026-12-10)


### Features

* **docs:** add the Testing your app guide, which declares req_options plug and retry, the two Scrypath Oban worker names and the operation, schema and document_ids job arguments supported in 0.4.x ([38d731b](https://github.com/szTheory/scrypath/commit/38d731b98c7743bed294eed3ef81e7642790794d))


### Bug Fixes

* **docs:** document the search result shape (records, page.total_hits, page.total_pages) ([38d731b](https://github.com/szTheory/scrypath/commit/38d731b98c7743bed294eed3ef81e7642790794d))
* **docs:** say that sort only breaks ties after relevance with the default ranking rules ([38d731b](https://github.com/szTheory/scrypath/commit/38d731b98c7743bed294eed3ef81e7642790794d))
* **docs:** say where the operator Mix tasks read the Meilisearch key from ([38d731b](https://github.com/szTheory/scrypath/commit/38d731b98c7743bed294eed3ef81e7642790794d))
* **docs:** show the Oban configuration (sync mode, queue name, queue) in one place ([38d731b](https://github.com/szTheory/scrypath/commit/38d731b98c7743bed294eed3ef81e7642790794d))

## [0.4.1](https://github.com/szTheory/scrypath/compare/scrypath-v0.4.0...scrypath-v0.4.1) (2026-12-02)


### Upgrade notes

Read these before upgrading.

**Before you promote a prepared index**

* **Promote only an index prepared by a `cutover?: false` run that returned `{:ok, _}`.** ScrypathOps checks index age, pending and failed work and settings. It cannot tell a complete prepared index from a partial or empty one.
* **Do not promote while a swap may still be queued:** after a reindex that timed out on the swap, after a promotion whose wait expired, or while a second operator may be promoting. Two processed swaps put the older data back.
* **After a run that returned an error, delete `<live>__reindex` before the next attempt.** It can be partial or empty and is still offered for promotion.
* **On a fresh install, `cutover?: false` followed by `Scrypath.apply_settings/2` or a plain `Scrypath.reindex/2` creates a live index newer than the prepared one, and the next run can delete the prepared index.** On a fresh install, run the first reindex with cutover on.
* **The 0.4.0 notes said the screen no longer promotes old data back. That is true only for the index age rule.** The screen does not check that the prepared index is complete or that no swap is queued, and it does not block promotion while a reindex is running.

**Reconcile backfill**

* `mix scrypath.reconcile MyApp.Blog.Post --action backfill --repo MyApp.Repo --batch-size 500 --backend meilisearch --sync-mode manual --index-prefix tenant` runs the backfill. A backfill needs `--repo` (or a configured repo) and `--batch-size`; a missing one stops the task with a message naming it.

See [Drift recovery](guides/drift-recovery.md#before-you-promote-a-prepared-index) and the `Scrypath.reindex/2` documentation.


### Features

* **cli:** add --batch-size to mix scrypath.reconcile for the backfill action ([848197f](https://github.com/szTheory/scrypath/commit/848197f541e4762a5b3a617c1156cbb263dafe2b))


### Bug Fixes

* **cli:** make mix scrypath.reconcile --action backfill run the recommended backfill ([848197f](https://github.com/szTheory/scrypath/commit/848197f541e4762a5b3a617c1156cbb263dafe2b))
* **docs:** document what Scrypath.reindex/2 creates, deletes and needs ([848197f](https://github.com/szTheory/scrypath/commit/848197f541e4762a5b3a617c1156cbb263dafe2b))
* **docs:** say when a prepared index is safe to promote and when it is not ([848197f](https://github.com/szTheory/scrypath/commit/848197f541e4762a5b3a617c1156cbb263dafe2b))
* **ops:** correct the promotion advice on the Help and Sync and index screens ([848197f](https://github.com/szTheory/scrypath/commit/848197f541e4762a5b3a617c1156cbb263dafe2b))

## [0.4.0](https://github.com/szTheory/scrypath/compare/scrypath-v0.3.21...scrypath-v0.4.0) (2026-12-01)


### Upgrade notes

Read these before upgrading.

**Settings**

* **Declared `sortable:` fields are now sent to Meilisearch** at the next `Scrypath.apply_settings/2` or `Scrypath.reindex/2`. Upgrading the package alone changes nothing on the server, and `mix scrypath.settings.diff` reports drift until then.
* **On a schema that declares `sortable:`, sortable attributes you set by hand are removed** at that apply. Add the ones you need to `sortable:` first. A schema without `sortable:` is left alone. See [Relevance tuning](guides/relevance-tuning.md#upgrading-from-0321-or-earlier).

**Writes and reindex**

* **Every document write sends the schema's `document_id` as primary key.** An index that is keyed on another field now rejects writes with `index_primary_key_already_exists` and has to be rebuilt.
* **Promoting during a running reindex is still not blocked.** It can leave older data live, even though `Scrypath.reindex/2` returns success. Promote only after your reindex call has returned.
* **A first managed reindex creates the live index** when there is none. Searches return nothing until the swap.
* **Reindex deletes an older leftover prepared index** (`<live>__reindex`) at the start of the next run, when it is no newer than the live index. After a cutover that index holds the previous data: copy it first if you keep it as a rollback copy. A deleted index cannot be recovered.
* **A short-lived empty claim index appears** during that cleanup.
* **A key limited to exact index names cannot create the claim index**, so the rerun refuses as before and you delete the leftover by hand.
* **A crash or an unknown delete outcome between the claim and the delete leaves the leftover** for manual deletion, together with the claim index. A key without `indexes.delete` gets an HTTP 403 on that rerun and leaves a claim index too. See [Drift recovery](guides/drift-recovery.md#upgrading-from-0321-or-earlier).

**Status, failed work and reconcile**

* **In `:oban` mode status and failed work now read `oban_jobs`** through the running Oban instance. You may see failures you did not see before.
* **The queue can be reported as not observed**, with a reason. The plain `Scrypath.failed_sync_work/2` call then returns `{:error, {:oban_queue_not_observed, reason}}`, even if Meilisearch has failed tasks; use `reason_class_counts: true` to keep those rows. A queue read that fails is an error. See [Sync modes and visibility](guides/sync-modes-and-visibility.md#what-status-and-failed-work-read).
* **`task_history_limit` is now per status**, and `{:error, {:task_history_truncated, _}}` no longer exists. A long history succeeds and is flagged as partial.
* **A task history the key cannot see is an error**, `{:error, {:task_history_not_visible, %{index_uid: uid}}}`, instead of an empty list.
* **Reconcile compares index creation times.** A prepared index that is not newer than the live one reports `cutover: :completed`; a missing or unreadable index reports it as not observed. Reconcile never recommends a reindex.
* **Retry by id** acts on the one retryable row with that id, and retries nothing when two rows with the id are retryable.

**API keys**

* Reconcile needs `indexes.get`. A key limited to exact index names also needs `<index>__reindex` for reconcile.
* Reindex needs `indexes.get`, and `indexes.delete` to remove a leftover. Reindex with cutover and promotion need `indexes.swap`.
* Run reindex with cutover, and promotion, with a key whose index list is `*`. Meilisearch 1.15 does not show a swap task to a key limited to specific indexes: the swap runs, but waiting for it fails with `task_not_found`.

**ScrypathOps (source checkout, not in the Hex package)**

* The screen blocks a prepared index that is not newer than the live one, so that index age rule no longer lets it promote old data back. It does not block promotion during a running reindex (see above).
* With `sync_mode: :oban`, promotion is blocked while the Oban queue was not read, for example where ScrypathOps runs without that Oban instance.
* On an Oban engine other than Basic or Lite, promotion stays available and the screen says the queue was not checked. Pending and failed sync jobs are unknown there, so check your Oban jobs before you promote. The other promotion blocks still apply.

**Tests**

* A module you pass as `meilisearch_client:` needs `get_index/2` for reconcile and reindex, and `delete_index/2` for reindex.


### Features

* **settings:** add Scrypath.apply_settings/2 to create the index if needed, apply its settings and wait ([f43f249](https://github.com/szTheory/scrypath/commit/f43f24917c93bdf2badb32cc2a0ffa0fbf5151d4))


### Bug Fixes

* **docs:** make the golden path work against a keyed Meilisearch, with filtered and newest-first search ([f43f249](https://github.com/szTheory/scrypath/commit/f43f24917c93bdf2badb32cc2a0ffa0fbf5151d4))
* **operator:** read the Oban queue in oban mode, or say that it was not observed ([f43f249](https://github.com/szTheory/scrypath/commit/f43f24917c93bdf2badb32cc2a0ffa0fbf5151d4))
* **operator:** report a task history the API key cannot see as an error instead of an empty one ([f43f249](https://github.com/szTheory/scrypath/commit/f43f24917c93bdf2badb32cc2a0ffa0fbf5151d4))
* **operator:** report reconcile cutover by index age and count only tasks of the current prepared index ([f43f249](https://github.com/szTheory/scrypath/commit/f43f24917c93bdf2badb32cc2a0ffa0fbf5151d4))
* **operator:** retry the retryable row when a Meilisearch task and an Oban job share an id ([f43f249](https://github.com/szTheory/scrypath/commit/f43f24917c93bdf2badb32cc2a0ffa0fbf5151d4))
* **operator:** stop recommending a reindex from reconcile ([f43f249](https://github.com/szTheory/scrypath/commit/f43f24917c93bdf2badb32cc2a0ffa0fbf5151d4))
* **operator:** succeed past 1,000 tasks by reading each status separately, and flag a partial history ([f43f249](https://github.com/szTheory/scrypath/commit/f43f24917c93bdf2badb32cc2a0ffa0fbf5151d4))
* **ops:** block promotion while the Oban queue was not read, and warn instead on an unsupported Oban engine ([f43f249](https://github.com/szTheory/scrypath/commit/f43f24917c93bdf2badb32cc2a0ffa0fbf5151d4))
* **ops:** say when the queue or the task history could not be read ([f43f249](https://github.com/szTheory/scrypath/commit/f43f24917c93bdf2badb32cc2a0ffa0fbf5151d4))
* **ops:** stop offering to promote a prepared index that is not newer than the live index ([f43f249](https://github.com/szTheory/scrypath/commit/f43f24917c93bdf2badb32cc2a0ffa0fbf5151d4))
* **reindex:** create the live index on a first managed reindex ([f43f249](https://github.com/szTheory/scrypath/commit/f43f24917c93bdf2badb32cc2a0ffa0fbf5151d4))
* **reindex:** remove an older leftover prepared index so that a managed reindex works a second time ([f43f249](https://github.com/szTheory/scrypath/commit/f43f24917c93bdf2badb32cc2a0ffa0fbf5151d4))
* **settings:** compare unordered settings as sets and atoms as strings, so atom ranking rules no longer fail a managed reindex ([f43f249](https://github.com/szTheory/scrypath/commit/f43f24917c93bdf2badb32cc2a0ffa0fbf5151d4))
* **settings:** name commands that exist in the settings drift message ([f43f249](https://github.com/szTheory/scrypath/commit/f43f24917c93bdf2badb32cc2a0ffa0fbf5151d4))
* **settings:** send the fields declared in sortable to Meilisearch ([f43f249](https://github.com/szTheory/scrypath/commit/f43f24917c93bdf2badb32cc2a0ffa0fbf5151d4))
* **sync:** send the schema document id as the primary key on every document write ([f43f249](https://github.com/szTheory/scrypath/commit/f43f24917c93bdf2badb32cc2a0ffa0fbf5151d4))

## [0.3.21](https://github.com/szTheory/scrypath/compare/scrypath-v0.3.20...scrypath-v0.3.21) (2026-11-26)


### Bug Fixes

* Scrypath can now use a Meilisearch server that has a master key. Earlier releases sent the API key in a header Meilisearch does not read, so every request failed with `401 missing_authorization_header`. The key is now sent as `Authorization: Bearer <key>`. A configured key takes precedence over headers or `:auth` passed in `req_options`; without a configured key, your own headers are left alone ([#189](https://github.com/szTheory/scrypath/issues/189)) ([aff9f6e](https://github.com/szTheory/scrypath/commit/aff9f6e6a7e5d0e6221ad123f27b61738488f115))

## [0.3.20](https://github.com/szTheory/scrypath/compare/scrypath-v0.3.19...scrypath-v0.3.20) (2026-11-21)


### Documentation

* The README is now short: what Scrypath is, when it fits and does not fit, install, one quick path that ends in a search result, and three links. The reference text it carried moved into the guides ([#160](https://github.com/szTheory/scrypath/issues/160)) ([8e717c9](https://github.com/szTheory/scrypath/commit/8e717c9de12e34642be1e9aaedfccebf42a62f00)).
* Shipped guides and docs no longer tell adopters to run repository-only maintainer tasks without saying they run from a source checkout and are not part of the Hex package. Links that pointed at the README page by mistake now point at the right page, and the golden-path config snippet uses the shape Scrypath reads (`config :scrypath, :defaults`).

### Notes

* No library behavior changes in this release.

## [0.3.19](https://github.com/szTheory/scrypath/compare/scrypath-v0.3.18...scrypath-v0.3.19) (2026-11-20)


### Documentation

* The README header now uses commit-pinned image URLs, so it loads on hex.pm, and HexDocs shows the new brand logo, favicon and code-block colors ([#139](https://github.com/szTheory/scrypath/issues/139), [#145](https://github.com/szTheory/scrypath/issues/145)).

### Notes

* No library behavior changes in this release. The ScrypathOps re-skin ([#138](https://github.com/szTheory/scrypath/issues/138)) and its favicon fix ([#143](https://github.com/szTheory/scrypath/issues/143)) are in the separate `scrypath_ops` app and are not part of this package.

## [0.3.18](https://github.com/szTheory/scrypath/compare/scrypath-v0.3.17...scrypath-v0.3.18) (2026-11-19)


### Features

* **telemetry:** add Oban worker upsert and delete spans and missing-record deletion events with a telemetry guide ([b67c964](https://github.com/szTheory/scrypath/commit/b67c964d34ec78392104749deff1e3e183885085))


### Bug Fixes

* **deps:** refresh Phoenix HTML security fix ([b67c964](https://github.com/szTheory/scrypath/commit/b67c964d34ec78392104749deff1e3e183885085))
* **deps:** update ecto to 3.14.3 and plug to 1.20.4 for published advisories ([852248c](https://github.com/szTheory/scrypath/commit/852248c670ab7abd76246321903d893467e79e60))
* **package:** keep repository-only verify tasks out of the Hex package ([b67c964](https://github.com/szTheory/scrypath/commit/b67c964d34ec78392104749deff1e3e183885085))
* **reindex:** create the target index with the document id primary key and count omitted records on a fresh target instead of deleting ([b67c964](https://github.com/szTheory/scrypath/commit/b67c964d34ec78392104749deff1e3e183885085))
* **sync:** bound id lists and backend writes at 1,000 ids, aggregate task receipts, and enqueue chunks transactionally with shared uniqueness ([b67c964](https://github.com/szTheory/scrypath/commit/b67c964d34ec78392104749deff1e3e183885085))
* **sync:** pass current records to related resolvers and cancel invalid persisted Oban job arguments without atom conversion ([b67c964](https://github.com/szTheory/scrypath/commit/b67c964d34ec78392104749deff1e3e183885085))
* **sync:** route backfill and reindex through Scrypath.Loader and page composite primary keys on the full key ([b67c964](https://github.com/szTheory/scrypath/commit/b67c964d34ec78392104749deff1e3e183885085))

### Upgrade notes

This release carries the v1.44 sync-correctness work. Read these before upgrading if you use custom loaders, related resolvers, backfill, reindex or Oban mode.

* **Backfill and reindex load through `Scrypath.Loader`.** Every batch now goes through the shared loader (`search_records/2` and `preload:`), so documents built by backfill and reindex match the ones built by inline and Oban sync. Caller paging and projection options are stripped, rows fanned out by joins are de-duplicated, and a nil primary key is guarded. If you passed your own query to backfill or reindex, your query scope is preserved; paging now uses every primary-key column and returns composite cursors, so code that stored a single-column cursor should store the cursor value it is given.
* **Id lists are bounded.** Loads and backend writes are capped at 1,000 ids; task receipts are aggregated across chunks; Oban chunks are enqueued transactionally with shared uniqueness. Invalid persisted job arguments are cancelled instead of crashing on atom conversion.
* **Related resolvers receive the current trigger records,** not stale ones.
* **New Oban worker telemetry.** Upsert and delete spans and a missing-record deletion event are emitted with stable metadata; see the telemetry guide.
* **Optional schema callbacks are declared** (`@optional_callbacks`), and hooks with the wrong arity are diagnosed. Mixed-behaviour annotation upgrades are documented in the guides.
* **Packaging.** The repository-only `mix verify*` maintainer tasks are no longer shipped in the Hex package; only the public `mix scrypath.*` operator tasks are. The examples (`phoenix_meilisearch`, `scrypath_ecommerce`) were updated for the explicit loader contract.
* **Oban mode needs `:repo`** (unchanged from 0.3.17): legacy upsert jobs enqueued before 0.3.16 still sync after upgrade.

## [0.3.17](https://github.com/szTheory/scrypath/compare/scrypath-v0.3.16...scrypath-v0.3.17) (2026-10-25)


### Bug Fixes

* **sync:** keep pre-0.3.16 Oban upsert jobs syncing after upgrade ([#114](https://github.com/szTheory/scrypath/issues/114)) ([7bcffe3](https://github.com/szTheory/scrypath/commit/7bcffe3a09441929dbc0b00c309a7c3ea36531f5))

## [0.3.16](https://github.com/szTheory/scrypath/compare/scrypath-v0.3.15...scrypath-v0.3.16) (2026-10-23)


### Upgrade notes

* **Oban mode needs a repo.** Upsert jobs now carry document ids and load current records when they run ([#108](https://github.com/szTheory/scrypath/issues/108)). Pass `repo:` when you sync, or configure it under `:scrypath`; without one, enqueueing raises. Upsert jobs queued by 0.3.15 or earlier were cancelled under 0.3.16 when no repo was available; 0.3.17 writes their snapshot instead. Draining the `:scrypath` queue before upgrading avoids both. See [Upgrading from 0.3.15 or earlier](guides/sync-modes-and-visibility.md#upgrading-from-0315-or-earlier).


### Features

* **scrypath_ops:** saved searches in Search, Sync and index, cross-schema Failed sync ([#109](https://github.com/szTheory/scrypath/issues/109)) ([66051a0](https://github.com/szTheory/scrypath/commit/66051a0abfcee9f7b538712308ec5175752977e3))


### Bug Fixes

* bound the mounted Ops shell path ([#101](https://github.com/szTheory/scrypath/issues/101)) ([f0e05bc](https://github.com/szTheory/scrypath/commit/f0e05bc8857f56f2a030faa45d4da09a510ef625))
* **deps:** patch decimal, plug_crypto and bandit advisories ([#111](https://github.com/szTheory/scrypath/issues/111)) ([b4b49b7](https://github.com/szTheory/scrypath/commit/b4b49b74b9fdd39bf1f6895b973dc2eea1c3b0e7))
* **ops-ui:** clarify search results, saving, and health details ([#106](https://github.com/szTheory/scrypath/issues/106)) ([29c287c](https://github.com/szTheory/scrypath/commit/29c287c8e732cddd13e435ccf601e06a39a65837))
* **ops-ui:** clarify search, saved searches, and recovery ([#105](https://github.com/szTheory/scrypath/issues/105)) ([b98933c](https://github.com/szTheory/scrypath/commit/b98933cecefdbed97264d3560ea13cc0fb131187))
* **ops-ui:** close [#109](https://github.com/szTheory/scrypath/issues/109) follow-ups and repair the full browser lane ([#110](https://github.com/szTheory/scrypath/issues/110)) ([58fbc78](https://github.com/szTheory/scrypath/commit/58fbc78a2f0b19a0fd644fb2a835851aae7b8662))
* **ops-ui:** improve mobile retained evidence ([017c738](https://github.com/szTheory/scrypath/commit/017c7389544291b30146d25b73239ed33296d7b7))
* **ops-ui:** restore plain controls and verify preview source ([#102](https://github.com/szTheory/scrypath/issues/102)) ([5d464b4](https://github.com/szTheory/scrypath/commit/5d464b453ae5243e85dadef913d9e9852dcc84be))
* **ops-ui:** streamline search results, validation and sync guidance ([#107](https://github.com/szTheory/scrypath/issues/107)) ([427dd1a](https://github.com/szTheory/scrypath/commit/427dd1ab95c791cd51630fbdc83fc16af90e1926))
* **sync:** load current records in Oban upsert jobs instead of replaying snapshots ([#108](https://github.com/szTheory/scrypath/issues/108)) ([bd0d961](https://github.com/szTheory/scrypath/commit/bd0d961bcb4484fd5a9e178ff07bf5ed5c2f0919))
* **tooling:** preserve UI review evidence across test runs ([#103](https://github.com/szTheory/scrypath/issues/103)) ([d3b9222](https://github.com/szTheory/scrypath/commit/d3b922224f8a0c4930956abcdc950c5796666650))
* **tooling:** preserve worktree lessons and check preview before edits ([#104](https://github.com/szTheory/scrypath/issues/104)) ([bd4c7b9](https://github.com/szTheory/scrypath/commit/bd4c7b91e7df637c4e1c72763440dab055c25f9a))

## [0.3.15](https://github.com/szTheory/scrypath/compare/scrypath-v0.3.14...scrypath-v0.3.15) (2026-10-04)


### Bug Fixes

* make operator recovery trustworthy and accessible ([#91](https://github.com/szTheory/scrypath/issues/91)) ([3ad154a](https://github.com/szTheory/scrypath/commit/3ad154a33f99cb200b791577aadc5970adc70ca2))

## [0.3.14](https://github.com/szTheory/scrypath/compare/scrypath-v0.3.13...scrypath-v0.3.14) (2026-10-01)


### Bug Fixes

* add cmake for ecommerce native fallback ([#88](https://github.com/szTheory/scrypath/issues/88)) ([9c785d9](https://github.com/szTheory/scrypath/commit/9c785d9cd179b6b2f1594987a2940ea7b7609e2a))
* **ecommerce:** keep setup processes from advertising server readiness ([#82](https://github.com/szTheory/scrypath/issues/82)) ([ad73b92](https://github.com/szTheory/scrypath/commit/ad73b92d5883b4136fa961e134c987a95939fac2))
* restore tenant-scoped search and facets ([#85](https://github.com/szTheory/scrypath/issues/85)) ([933ad30](https://github.com/szTheory/scrypath/commit/933ad30645c41df9f21dd4ddfd2d5b93fbd48620))
* secure and verify maintained dependency graphs ([#84](https://github.com/szTheory/scrypath/issues/84)) ([2832e91](https://github.com/szTheory/scrypath/commit/2832e91d725d70eff9ba11d08052260ba17e2747))

## [0.3.13](https://github.com/szTheory/scrypath/compare/scrypath-v0.3.12...scrypath-v0.3.13) (2026-09-25)


### Bug Fixes

* complete Phase 161 release and package-proof closeout ([#77](https://github.com/szTheory/scrypath/issues/77)) ([465aef9](https://github.com/szTheory/scrypath/commit/465aef9bc6c9c05fb021b5aa3d5b6b584aed568d))

## [0.3.12](https://github.com/szTheory/scrypath/compare/scrypath-v0.3.11...scrypath-v0.3.12) (2026-08-25)


### Bug Fixes

* **release:** keep demo runbook outside package parity scope ([#60](https://github.com/szTheory/scrypath/issues/60)) ([682c9c1](https://github.com/szTheory/scrypath/commit/682c9c116aed4846e85ee010d1384330c0fe5aea))

## [0.3.11](https://github.com/szTheory/scrypath/compare/scrypath-v0.3.10...scrypath-v0.3.11) (2026-08-25)

### Added

- **ScrypathOps operator experience:** ships the v1.33-v1.35 admin UI, dual-theme design system, WCAG AA contrast gate, deterministic motion proof, and the `scry/path` brand identity ([#43](https://github.com/szTheory/scrypath/pull/43), [#49](https://github.com/szTheory/scrypath/pull/49)).
- **Mounted ecommerce proof:** adds zero-touch Docker verification for mounted routing, failed-sync triage, and zero-downtime swaps, enforced by the required `ecommerce-mounted-smoke` check ([#57](https://github.com/szTheory/scrypath/pull/57)).

### Changed

- **Dependency security:** closes audited dependency graphs across the core library, legacy Phoenix example, ScrypathOps, and ecommerce demo, including Req/Swoosh runtime coverage and explicit Plug compatibility bounds ([#57](https://github.com/szTheory/scrypath/pull/57)).
- **Maintenance:** refreshes Credo, Ecto, Ecto SQLite, and the official checkout/cache/setup-node GitHub Actions while preserving reviewed transitive locks ([#58](https://github.com/szTheory/scrypath/pull/58)).

### Bug Fixes

- **tests:** serialize the options test module to remove flaky stderr capture ([#42](https://github.com/szTheory/scrypath/pull/42)).
- **phase105-e2e:** run the E2E server on a non-sandbox database so the active index populates ([#40](https://github.com/szTheory/scrypath/issues/40)) ([c79ae3b](https://github.com/szTheory/scrypath/commit/c79ae3bfc91f487ef4e463517ee8e5a5dee5dd7a)).
- **operator proof:** build the ScrypathOps assets in CI and align shell contracts with the inline brand mark ([#49](https://github.com/szTheory/scrypath/pull/49)).

## [0.3.10](https://github.com/szTheory/scrypath/compare/scrypath-v0.3.9...scrypath-v0.3.10) (2026-06-03)


### Bug Fixes

* **release:** include docs/jtbd-gap-map.md in the Hex package ([#38](https://github.com/szTheory/scrypath/issues/38)) ([2aa180b](https://github.com/szTheory/scrypath/commit/2aa180b0105b57a5693e15bc80dab02d9b203199))

## [0.3.9](https://github.com/szTheory/scrypath/compare/scrypath-v0.3.8...scrypath-v0.3.9) (2026-06-03)


### Features

* **97-03:** add mix verify.phase97 task scaffold ([885f93d](https://github.com/szTheory/scrypath/commit/885f93d4f0075adaffe903c3e1d61cc0e8487d13))
* **98-04:** add focused verify.phase98 gate task ([3c794c0](https://github.com/szTheory/scrypath/commit/3c794c0382ae4f317087bb32990604c765b743ba))
* **99-02:** add dedicated verify.phase99 trust gate task ([0a3bf6b](https://github.com/szTheory/scrypath/commit/0a3bf6bda8c1f0cbdb647ad55affbb4abaf981c8))
* **ops-ui:** operator console iteration + v1.28–v1.32 reconciliation ([#35](https://github.com/szTheory/scrypath/issues/35)) ([1fcea7c](https://github.com/szTheory/scrypath/commit/1fcea7cb99d2ab9c33704e170085dcc09180dfe5))

## [0.3.8](https://github.com/szTheory/scrypath/compare/scrypath-v0.3.7...scrypath-v0.3.8) (2026-05-27)


### Features

* **92-01:** add __scrypath__(:tenant_field) accessor ([d39cdab](https://github.com/szTheory/scrypath/commit/d39cdab3e8337154fb07dea487939e6c74fdedff))
* **92-01:** add tenant_field NimbleOptions and normalization pass ([b128ab0](https://github.com/szTheory/scrypath/commit/b128ab0e8183bd894a8a1b2ca2f4a55d3f2cc150))
* **92-02:** ensure projection and options changes are committed ([a6787f1](https://github.com/szTheory/scrypath/commit/a6787f1d95e98a8d75d4ae88c7cd35dd226ebcf3))
* **92-02:** implement tenant field post-hook merge for search_document/1 lib/scrypath/projection.ex test/scrypath/projection_test.exs test/scrypath/options_test.exs ([30eb51a](https://github.com/szTheory/scrypath/commit/30eb51a099be562f9be8ac5ff158e7f7e3bee8dd))
* **93-01:** expose tenant_field in schema_capabilities/1 ([3550a06](https://github.com/szTheory/scrypath/commit/3550a0604463092f69b3f61bbb67726fb8cbc32d))
* **93-02:** add tenant_scope: option and injection logic ([8d4f3a3](https://github.com/szTheory/scrypath/commit/8d4f3a378e0a19b926a5754514a2c33dea6ab4db))
* **95-01:** interface contracts and test fakes for facet search ([df057ff](https://github.com/szTheory/scrypath/commit/df057ff7e6a6ba87cbd45931e1cbaf68258b7152))
* **95-01:** meilisearch provider implementation for facet search ([ea95b41](https://github.com/szTheory/scrypath/commit/ea95b41d65761b10b24a494cec4c27d642219bda))
* **95-02:** facade API and routing for facet search ([7e4e5ec](https://github.com/szTheory/scrypath/commit/7e4e5ecfd5af1e0e631d5b01e2ea33c4272f8ef5))


### Bug Fixes

* format ScrypathOps search playground adapter ([9da0fda](https://github.com/szTheory/scrypath/commit/9da0fda37e948284a93bec36686e0637579180ef))

## [Unreleased]

### Upgrade notes

* **Schema hooks now implement `Scrypath.Schema`.** `use Scrypath` adds this
  behaviour automatically. If your schema uses `@impl` for another behaviour,
  add `@impl Scrypath.Schema` before each implemented `search_document/1`,
  `search_document_id/1` and `search_records/2` hook. Otherwise Elixir emits
  missing-`@impl` warnings, which fail builds using `--warnings-as-errors`.
  Hooks must be public `def` functions; a private `defp` at a callback's arity
  also produces a compiler warning. The hooks remain optional.


### Added

- **v1.26: High-Cardinality Facet Search** — Shipped `Scrypath.search_facet_values/4` first-class function and `Scrypath.FacetSearchResult` struct for idiomatic high-cardinality facet search wrapping Meilisearch's `/facet-search` endpoint. Includes concrete LiveView type-ahead examples in ExDoc.
- **v1.25: Tenant-Safe Search Access** — Shipped `tenant_field:` schema declaration and `tenant_scope:` hard-injection on `Scrypath.search/3` to prevent silent multi-tenant data leaks. Includes a canonical Multitenancy Guide (`guides/multitenancy.md`).
- **v1.24: Related-Data and Dependency Propagation** — Shipped `Scrypath.sync_related/3` public API and `RelatedWorker` (Oban) for explicit fan-out search indexing of associated records without hidden Ecto callbacks. Includes a dedicated guide (`guides/related-data-and-reindexing.md`).
- **v1.22: Composition and Real-App Depth** — Shipped a bounded composition layer for reusable presets, scopes, and UI metadata without weakening the runtime boundary. Includes a guide on composing real-app search (`guides/composing-real-app-search.md`).
- **v1.21: Query Toolkit and Phoenix Edge Helpers** — Shipped a public framework-light query-param toolkit and optional Phoenix URL/form/LiveView helpers for param normalization. Includes a guide on request-edge search (`guides/request-edge-search.md`).
- **v1.20: Search Module Foundation** — Shipped a thin context-owned ergonomics layer for declarative search modules.
- **Maturity Gate** — Established `mix verify` and `mix verify.all` as canonical repository hygiene and maturity gates, consolidated into CI.

### Changed

- Refactored internal code to use implicit `try` blocks for better readability as suggested by Credo.
- Made `Scrypath.FacetSearchResult` a public documented module.
- Consolidated CI `quality` job to use the new `mix verify` Maturity Gate.

### Added (Previous)

- Example app **`examples/phoenix_meilisearch/`** — Postgres + Meilisearch Docker Compose (explicit network), path dependency on Scrypath, and **`scripts/smoke.sh`** for an integration smoke (Ecto insert → `Scrypath.sync_record` → hydrated `Scrypath.search`). Documented from the root README; **`CONTRIBUTING.md`** CI section updated to list all workflow jobs.
- **OPS14-01:** Operator failure rollups — `FailedWork.reason_class_counts/1`, `%ReasonClassCounts{}`, opt-in `reason_class_counts: true` on `Scrypath.failed_sync_work/2` returning `%FailedSyncWorkInspection{}`, `failed_work_counts` on `%Reconcile{}`, human rollup + per-row `reason_class=` and **`--json`** / **`--no-class-summary`** on `mix scrypath.failed`.
- `mix verify.meilisearch_smoke` — CI/local entrypoint for curated live Meilisearch integration tests; GitHub Actions job `meilisearch-smoke`; optional `compose.yaml` for local Meilisearch.
- **TUNE14-01 / TUNE14-02:** `Scrypath.Meilisearch.Settings.hot_apply/3` for allow-listed live settings PATCHes (`synonyms`, `stop_words`, `typo_tolerance`) with `acknowledge_live_index: true`, task wait, and telemetry `[:scrypath, :settings, :hot_apply]`; operator entrypoint `mix scrypath.settings.hot_apply`; guides updated in `guides/relevance-tuning.md` and `guides/operator-mix-tasks.md`.
- Maintainer doc `docs/search-backend-sre.md` — SRE-oriented Meilisearch + Scrypath telemetry signals, anti–alert-fatigue guidance, and common operational footguns (cross-linked from README and `docs/operator-support.md`).
- Faceted search on the common path: schema `faceting:` (FACET-01/02/10), `Scrypath.search/3` options `:facets` / `:facet_filter` with `{:error, {:unknown_facet, _}}` validation (FACET-03), Meilisearch payload keys `facets` / `facetFilters` (FACET-04/09), `%Scrypath.SearchResult.Facets{}` decoding (FACET-05/06), and settings merge for `filterableAttributes` + `facetSearch` (FACET-07). ExDoc extra `guides/faceted-search-with-phoenix-liveview.md` documents Phoenix LiveView patterns.
- Relevance tuning for Meilisearch-first settings: declarative translation for **TUNE-01** (synonyms / typo tolerance / ranking rules / distinct attribute / stop words), **TUNE-02** synonym list sugar, **TUNE-05** `verify_applied/3` + `Client.get_settings/2` drift primitive, **TUNE-03** managed-reindex verify step, **TUNE-04** reindex-time ranking-rules guard, **TUNE-07** `mix scrypath.settings.diff`, **TUNE-08** `mix scrypath.settings.read`, and **TUNE-06** per-repo `Application.get_env/3` cascade in `Scrypath.Config.resolve!/1` (with optional `otp_app` when `Application.get_application/1` is nil).
- `mix verify.workspace_clean` — fails if the working tree has uncommitted or untracked files under packaged paths (`lib/`, `test/`, `guides/`, `docs/`, and other `mix.exs` `package.files` entries). Integrated into all three publish paths (`ci.yml` quality job, `release-please.yml` publish-hex job, `publish-hex.yml` manual recovery).
- `mix verify.release_parity X.Y.Z` — compares the published Hex tarball's `lib/ + guides/ + docs/` file list against the git tag of the same version. Exit codes: `0` parity, `2` drift, `1` runtime error. Runs daily via `verify-published-release.yml` cron and auto-files a deduplicated GitHub issue on drift.

### Changed

- **LIB-01:** Clearer sync outcomes—tagged `{:invalid_options, field, message}` from NimbleOptions on search option validation, shared `Scrypath.Errors.format_reason/1` for exception copy, and `@doc` on public sync/delete entrypoints describing `:accepted` vs `:completed`.
- **LIB-02:** Documentation and typespec clarity for `Scrypath.Query`, richer runtime option `doc:` strings for sync timing knobs, and an **Entry points** map in `Scrypath` module docs (no new macros).
- **LIB-03:** `guides/overview.md` added to the published-guide contract list; README and `docs_contract_test` assert sync visibility spine strings stay wired.
- Posture **D** normalization for schema `settings:` maps (camelCase in, canonical atom keys out) is documented in `guides/relevance-tuning.md` alongside the relevance workflow.
- GitHub Actions CI runtime upgraded to Node 24 — `actions/checkout@v6` and `actions/cache@v5` across all jobs in `.github/workflows/ci.yml` (clears the Node 20 deprecation ahead of the 2026-09 removal).

### Notes

- Adopters should read the **Versioning and upgrades** section in `README.md` for semver posture and upgrade expectations; maintainers should follow `docs/releasing.md` for verify gates and Release Please (without duplicating the full `mix verify.phase11` task list here).
- Release-parity gates were motivated by a historical **tag vs default-branch** divergence in an earlier cycle; see `docs/releasing.md` § Historical context.

## [0.3.7](https://github.com/szTheory/scrypath/compare/scrypath-v0.3.6...scrypath-v0.3.7) (2026-05-25)


### Features

* **80-01:** implement query params toolkit contract ([931c0f9](https://github.com/szTheory/scrypath/commit/931c0f9e1b860d2b797bec987bdbc5bf9c5188a9))
* **81-01:** add query param normalization contract ([7d64ee8](https://github.com/szTheory/scrypath/commit/7d64ee8e5e91cea7f5e8e90ff6814f88aa896ebd))
* **81-02:** add Phoenix query param helpers ([f9f2dc3](https://github.com/szTheory/scrypath/commit/f9f2dc36386eff11f76ea681b121788b8c466841))
* **89-01:** define sync_related/3 entrypoint ([864bdb8](https://github.com/szTheory/scrypath/commit/864bdb8a61024bdba8fbefbebc96d909b982f945))
* **89-01:** implement fan_outs validation ([7d10cbe](https://github.com/szTheory/scrypath/commit/7d10cbe35def5d71a65594c74d822416a7675401))
* **89-02:** implement sync_related/3 execution flow and RelatedWorker ([c6a7037](https://github.com/szTheory/scrypath/commit/c6a703793428c0da5f4c4b9c4ceb6b65ad0491d3))
* **90-01:** propagate RelatedWorker errors for retry/cancel ([f5ca37e](https://github.com/szTheory/scrypath/commit/f5ca37e847db28bfca7520ff2ae98a70f3a56ad3))
* **91-02:** create Mix.Tasks.Verify.Phase91 + register in mix.exs preferred_envs ([177d661](https://github.com/szTheory/scrypath/commit/177d66144521487e07ef65a04c8131993856c2d1))
* **91-02:** invert related-data docs-contract assertion + [@verify](https://github.com/verify)_phase91 + stays-wired test ([b1906f8](https://github.com/szTheory/scrypath/commit/b1906f88c5c8ecb34da764e9d75c7ceda34e2bce))
* **91-03:** add Author schema, migration, Post extension with fan_outs (Task 1) ([a899d68](https://github.com/szTheory/scrypath/commit/a899d683ee0fcb3f1d54fdbac19e48cbc16313d8))
* **91-03:** add inline + oban fan-out smoke tests and update README (Task 3) ([9ea6b13](https://github.com/szTheory/scrypath/commit/9ea6b13d1084519c0d451c7be5a39ea43329ecd4))
* **91-03:** add ScrypathDemo.Blog context with update_author/3 + arity-safe resolver (Task 2) ([db5d284](https://github.com/szTheory/scrypath/commit/db5d28482b7482cbf42e5b9420e3f59b6bc50073))
* **v1.22:** ship composition and real-app depth ([9249c52](https://github.com/szTheory/scrypath/commit/9249c521934c4a86490b99c1aa8410642d5cfb05))


### Bug Fixes

* **81-01:** stabilize normalized param ordering ([7e383e9](https://github.com/szTheory/scrypath/commit/7e383e93fa469808eb4317eb4e3c9bd115f99cca))
* **91-02:** remove hidden-module backtick reference to unblock docs warnings-as-errors ([f4d9334](https://github.com/szTheory/scrypath/commit/f4d9334c9587315599def3cf2e5033cdabd0354d))
* **91-04:** replace broken use Scrypath fan_outs snippet with hand-written accessor pattern ([a45b64e](https://github.com/szTheory/scrypath/commit/a45b64e75450b015f6e9f1903c9cb4cf41014cd7))
* **phase80:** narrow query params request-edge contract ([defb012](https://github.com/szTheory/scrypath/commit/defb012e25b48f99661042f728880a93c15fbfd0))
* **related_worker:** serialize meilisearch_url and meilisearch_api_key into Oban job args ([ec0fce1](https://github.com/szTheory/scrypath/commit/ec0fce185d2310c24267ab2d02de07fb77df0b0a))
* **state:** restore milestone name/status after record-session clobber ([cfe4154](https://github.com/szTheory/scrypath/commit/cfe4154b0f9b59ec7af392d302188b192334a59c))

## [0.3.6](https://github.com/szTheory/scrypath/compare/scrypath-v0.3.5...scrypath-v0.3.6) (2026-05-08)


### Features

* **65-01:** add playbook run failure enrichment ([c92852f](https://github.com/szTheory/scrypath/commit/c92852f3c2208b05bb14ecad44027a7c2ab0417e))
* **65-02:** async playbook run lifecycle ([73b687e](https://github.com/szTheory/scrypath/commit/73b687eb01459b64d88674b4f33d6f3029912f2a))
* **65-03:** add structured playbook run failure UI ([89b3409](https://github.com/szTheory/scrypath/commit/89b3409ba4b55eba836f30563e14c8fba1d949ae))
* **65-04:** harden playbook run lifecycle tests ([63bb8f3](https://github.com/szTheory/scrypath/commit/63bb8f33a1c7bbaf37c3b77d59bc9f5a960005cf))
* **65:** automate playbook run lifecycle verification ([193fe36](https://github.com/szTheory/scrypath/commit/193fe364b519bf9bd27ad63b060e95794c394b96))
* **66-02:** align runner parity with scrypath contract ([f1e289e](https://github.com/szTheory/scrypath/commit/f1e289ef80b3df282fc23784fcdee19d59b58318))
* **71-01:** make Sigra optional in ops UI boot path ([9aee601](https://github.com/szTheory/scrypath/commit/9aee6017d7b79bd3792ee30c6cd9a91a890252fe))
* **71-02:** add Sigra runtime integration ([85db7ee](https://github.com/szTheory/scrypath/commit/85db7ee794579159869d55c5a45b4aedd42405cb))
* **71-03:** add namespace fence task ([f72bbf3](https://github.com/szTheory/scrypath/commit/f72bbf36f0875eb9b15be75e752aea1c8795bd97))
* **71-03:** lock audit prefixes in CI ([ffcec6d](https://github.com/szTheory/scrypath/commit/ffcec6dbe5e03fbfc3281a6826c178eeb54713ea))
* **72-02:** gate posture swap_live action ([1aaa556](https://github.com/szTheory/scrypath/commit/1aaa556a70984c8baff99643613500ec8296b19a))
* **72-02:** gate sync-drift swap_live action ([c31f0e6](https://github.com/szTheory/scrypath/commit/c31f0e65190a9bfdad45288245e05fce739c018b))


### Bug Fixes

* **66:** align playbook schema docs with runner contract ([61b9bff](https://github.com/szTheory/scrypath/commit/61b9bff9f08a4bc3884bb0a46ae3e422f818bcca))
* **72-01:** gate failed-sync retry and preserve local state ([b1ab863](https://github.com/szTheory/scrypath/commit/b1ab8633af32e5e955fffcae91975ed223634bc4))
* **72-01:** gate playbook delete and keep run paths ungated ([3068a9a](https://github.com/szTheory/scrypath/commit/3068a9a8508347b33e6731bcd4982522a18fb11e))
* **76-01:** fail fast when live adopter services are down ([96d9f76](https://github.com/szTheory/scrypath/commit/96d9f76bb510ce489e3128dbea777a2886aafb53))
* align opsui auth mode contract test ([58c9487](https://github.com/szTheory/scrypath/commit/58c948707d1a13e9362c9feb3b7fa4589e371fff))
* align readme wording with telemetry contract ([6906e8e](https://github.com/szTheory/scrypath/commit/6906e8e10bc859e4a866a3a71f38346b24ffd433))
* keep sigra optional compile warning-free ([6d78087](https://github.com/szTheory/scrypath/commit/6d780874151a64ae20dd025defb1159363b3b9d3))
* prepare scrypath_ops deps in quality CI ([3b27e57](https://github.com/szTheory/scrypath/commit/3b27e57477955942c5c71d2ad580e0578830c6f6))
* restore CI contract after main reconciliation ([bb51053](https://github.com/szTheory/scrypath/commit/bb5105352050181a206f7256edc2d5424dcb6e59))
* restore readme product-shape contract ([acff4ef](https://github.com/szTheory/scrypath/commit/acff4ef33141d44eb82b358da931d538095583b4))
* run verify.adopter in test env ([693b62e](https://github.com/szTheory/scrypath/commit/693b62e2e31cd33bccda8795ae728a79703e4fca))
* satisfy dialyzer in namespace fence ([156d355](https://github.com/szTheory/scrypath/commit/156d3559cc832865bd59403b870d4081cef31549))
* silence exdoc readme path warning ([8d9036e](https://github.com/szTheory/scrypath/commit/8d9036ea5f70b3b4d8c10b5b68031ddfe6c66e7d))

## [0.3.5](https://github.com/szTheory/scrypath/compare/scrypath-v0.3.4...scrypath-v0.3.5) (2026-04-23)


### Features

* **39-01:** quads and federation_weight validation in Entries.normalize ([118368e](https://github.com/szTheory/scrypath/commit/118368e2f704dbd2efe554ce841bcc2a95a2bdbc))
* **39-01:** search_many quad pipeline and fed_opts on search_many rows ([4cde8fc](https://github.com/szTheory/scrypath/commit/4cde8fcbe0b2effcf300015544850cee4ac706c8))
* **39-02:** Meilisearch federationOptions.weight per query ([d11add2](https://github.com/szTheory/scrypath/commit/d11add28c1d4595af32f982ac4769be31ea1df62))
* **39-02:** merge_hit_order decode and MultiSearchResult.merge_projection ([39e62fb](https://github.com/szTheory/scrypath/commit/39e62fb4bb8f1292dcb6d881a22f041ec8a562b6))
* **39-02:** weighted FakeBackend, tests, and federation docs ([a9e794d](https://github.com/szTheory/scrypath/commit/a9e794dee6f14433a396b2874555a4d769a0254e))
* **41-01:** add Mix.Tasks.Verify.Phase41 doc-contract verify slice ([881c536](https://github.com/szTheory/scrypath/commit/881c53608441454d304e5381a0d8b704c543ff48))
* **41-01:** register verify.phase41 in Mix.Project cli preferred_envs ([328b827](https://github.com/szTheory/scrypath/commit/328b827862b2debb96436984daf557198a618d9d))
* **43-01-01:** validate per_query and project Meilisearch ranking fields ([bfb4682](https://github.com/szTheory/scrypath/commit/bfb4682938709047abfdef11e5bda2f1c5db2ad7))
* **43-01-02:** surface ranking score details in search telemetry ([2a4182c](https://github.com/szTheory/scrypath/commit/2a4182cb8615d19e8cdb201cd70f4c27b383da2d))
* **43-02-01:** shallow Map.merge for per_query in search_many normalize ([cf0bf48](https://github.com/szTheory/scrypath/commit/cf0bf48c48487a9a54a13923aa581c779675382c))
* **43-03-01:** add mix verify.phase43 thin composer ([4467849](https://github.com/szTheory/scrypath/commit/4467849e3c86b1748c5dce0cc35ad5bc1475c58d))
* **44:** add ScrypathOps Phoenix shell and prod auth gate ([9d0a90e](https://github.com/szTheory/scrypath/commit/9d0a90ec373b54110dc9707ed157efb859381cb3))
* **48-01:** add ScrypathOpsWeb.Nav.primary for ops nav ([70b847e](https://github.com/szTheory/scrypath/commit/70b847e94bf230a04c1f271bc0cdb01111e57ed8))
* **48-01:** render ops shell nav from Nav.primary/0 ([63f76a9](https://github.com/szTheory/scrypath/commit/63f76a98312159f428e507664b5fd68c11d8786b))
* **48-02:** add mix scrypath_ops.check_nav_contract ([b29fa28](https://github.com/szTheory/scrypath/commit/b29fa28a30765570ebbe74f2e9ce613eef664bd0))
* **48-03:** add posture headline, evidence, and next checks for JTBD 1 ([91b2257](https://github.com/szTheory/scrypath/commit/91b2257dc53928e88226aa7eece47a913cd3b7b3))
* **49-01:** add ops_main_width variant to ops shell layout ([bd191f2](https://github.com/szTheory/scrypath/commit/bd191f20b98311afc99a39fe1948e8aff9263cf5))
* **49-01:** add OpsUi page header and panel components ([dfc7f62](https://github.com/szTheory/scrypath/commit/dfc7f6272d604ebed6cd0c052838b597e08294cb))
* **49-01:** import OpsUi in html_helpers for LiveViews ([6ed65c9](https://github.com/szTheory/scrypath/commit/6ed65c93e1525eb1c38e06998b39e07247bc3bfa))
* **50-01:** add skip link and ops-main landmark to :ops layout ([e2dd725](https://github.com/szTheory/scrypath/commit/e2dd72550c32df92b69d55adf798b3f2a1d22bc3))
* **50-01:** add stable ops-page-title id on ops_page_header h1 ([ec70de1](https://github.com/szTheory/scrypath/commit/ec70de191340febb27647102b119a1a07b206ae2))
* **50-02:** add landmark sections and table column scope on PostureLive ([426dd65](https://github.com/szTheory/scrypath/commit/426dd65b19a23c7760fa786dd87737508a0f31f0))
* **50-02:** semantic sections and table headers on FailedSyncLive ([8684b02](https://github.com/szTheory/scrypath/commit/8684b028a05955e2d7024de1c2828b05b875fe4a))
* **50-02:** tables and sections for reconcile and drift on SyncDriftLive ([0e15487](https://github.com/szTheory/scrypath/commit/0e1548796582949be3e25ad26729341f742bc2fe))
* **50-03:** fieldset chapters and federation status region on SearchLive ([0bb5115](https://github.com/szTheory/scrypath/commit/0bb5115241cc8ebd5719fc811ddc5882ab3344d8))
* **52-02:** add Scrypath.Search.Error for bang search failures ([123b506](https://github.com/szTheory/scrypath/commit/123b506afd647ad4bc527fefc9a516eef4c4799f))
* **52-02:** raise Scrypath.Search.Error from bang search helpers ([377beff](https://github.com/szTheory/scrypath/commit/377beff148b8202f47e723c46285f75b7e7c07e1))
* **60-01:** add Playbook.Runner dispatch bridge for validated playbooks ([d6adf68](https://github.com/szTheory/scrypath/commit/d6adf683b3ab380c24bb2baed7f07862bec3f1f7))
* **60-01:** add Playbook.Store with basename-only path containment ([2dfd1f6](https://github.com/szTheory/scrypath/commit/2dfd1f68f26615d68b65fd7bd96e241bc5e18848))
* **60-01:** wire SCRYPATH_OPS_PLAYBOOK_DIR and dev/test workspace dirs ([51efe12](https://github.com/szTheory/scrypath/commit/51efe12f71d55a858e7fbb1a8fe7b93b1c1c79b4))
* **60-02,60-03:** PlaybookLive UI and ops nav for saved playbooks ([731fc7c](https://github.com/szTheory/scrypath/commit/731fc7c2a82bb078aa3713a566c3690ea6dac267))
* **60-02:** register PlaybookLive at /ops/playbooks ([46acc02](https://github.com/szTheory/scrypath/commit/46acc022ac0f5c5c178bccd1ada52adedcb92b78))
* **62-01:** optional playbook title, description, and tags in V1 ([c00a02b](https://github.com/szTheory/scrypath/commit/c00a02b4b3799a2da0a160ff6b52c41d3f919db8))
* **62-02:** playbook store rename, duplicate, and basename suggest ([507f6f1](https://github.com/szTheory/scrypath/commit/507f6f1fd8565fbe2773337b666e6b96214b159a))
* **62-03:** SearchLive save search as playbook with V1 preview ([baa9a51](https://github.com/szTheory/scrypath/commit/baa9a514a5d6f66a2f646441e947593ba518cdbd))
* **62-04:** PlaybookLive catalog metadata, rename, and duplicate ([1b8f1f3](https://github.com/szTheory/scrypath/commit/1b8f1f3477f957c1236bb0021115b3b7b63e404a))
* **ci:** add scrypath-ops CI job for OPSUI (47-01) ([9857450](https://github.com/szTheory/scrypath/commit/9857450923af62cc574a9fdfdb1211d70d34452b))
* **FED-02:** expand {:all, …} in search_many before normalize ([d66edb8](https://github.com/szTheory/scrypath/commit/d66edb8cb53475b984739efa68e94a7646677005))
* **ops:** phase 59 playbook v1 codec, docs, and planning closure ([868d04e](https://github.com/szTheory/scrypath/commit/868d04e10ea7885666b6c3a398cee40796e562ae))
* **opsui:** add mix verify.opsui and formatter inputs (47-02) ([3e88a6f](https://github.com/szTheory/scrypath/commit/3e88a6feee2b5893f74ced0564020bf5a8ef4c87))
* **opsui:** complete phase 46 search playground and federation honesty ([7de764b](https://github.com/szTheory/scrypath/commit/7de764bc796846d8b637763de11aa1e737c29473))
* **opsui:** ship phase 45 posture, failed sync, and drift LiveViews ([2e11eda](https://github.com/szTheory/scrypath/commit/2e11eda838f3d687098fd1ec221b4cc4251f2f95))
* **phase-58:** B1 library QoL (LIB-01..03) ([7c91f87](https://github.com/szTheory/scrypath/commit/7c91f87146631c699cbaf443f32cb659b8b373d9))
* **scrypath_ops:** add playbooks validate mix task and examples (63-02) ([bfb174f](https://github.com/szTheory/scrypath/commit/bfb174f593d5a92e6f78312a1083f043d34d9c1d))
* **scrypath_ops:** complete phase 49 ops UI scaffold, theming, and shell tests ([be5b197](https://github.com/szTheory/scrypath/commit/be5b1977016211280ac0cb9dd39efbb70bccc6e4))


### Bug Fixes

* **57-01:** restore STATE frontmatter; link EVID-01 ledger in ROADMAP (57-01-06/07) ([04e5c92](https://github.com/szTheory/scrypath/commit/04e5c9228ef7b60c57695a5996aa8c9bcd87f8a9))
* restore main CI stability ([#13](https://github.com/szTheory/scrypath/issues/13)) ([126340d](https://github.com/szTheory/scrypath/commit/126340dc758d5957990f09f71bda70d5d98e6221))
* **state:** repair frontmatter after phase 57 session ([4eda255](https://github.com/szTheory/scrypath/commit/4eda255d404412d0af7e32c2a236ee945245c4b1))

## [0.3.4](https://github.com/szTheory/scrypath/compare/scrypath-v0.3.3...scrypath-v0.3.4) (2026-04-20)


### Features

* **034-01:** slim README Quick Path with canonical string status ([217596a](https://github.com/szTheory/scrypath/commit/217596ab4a90dc8b05e9d53f94eb9c706f458ed8))
* **36-01:** opt-in nested facet paths and hierarchy expansion ([9be8e8b](https://github.com/szTheory/scrypath/commit/9be8e8b1b33577e890a7ca56793e1055f11194a3))
* **36-02:** dotted facet names in settings merge and drift tests ([00bc51e](https://github.com/szTheory/scrypath/commit/00bc51eb287e76130a744d6f06680d18fc0a2f31))
* **36-03:** hierarchical facets guide, verify.phase36, and contracts ([cec43ea](https://github.com/szTheory/scrypath/commit/cec43ea80498de75b96b88d094b16196c87c93fd))
* **37-01:** add Scrypath.Facets.Disjunctive.merge_distributions ([700021f](https://github.com/szTheory/scrypath/commit/700021fa8efc0ea003ef2e47185d6383fd9c0c7e))
* **38:** add search_within_facet/4, guide contracts, and mix verify.phase38 ([d6a3d9e](https://github.com/szTheory/scrypath/commit/d6a3d9eefb25542d8fce8fdc9331d8f12b5fa198))
* **phase-27:** index contract drift report and reconcile opt-in ([ebc4e21](https://github.com/szTheory/scrypath/commit/ebc4e21048494e76763d451664fdbf0bdff0f71d))
* **phase-28:** index contract drift CLI, docs, and verify.phase28 ([3bbbe3f](https://github.com/szTheory/scrypath/commit/3bbbe3fcc1c564969dc190f97b5242c7451a0405))


### Bug Fixes

* **ci:** credo cleanups, ExDoc extras for CONTRIBUTING, federated decode split ([af9a6b2](https://github.com/szTheory/scrypath/commit/af9a6b25af73bc0f7a80adc89b5260e9d5ae510b))
* **ci:** format options, widen feat(18) git window, isolate Hex in consumer smoke ([fb327fa](https://github.com/szTheory/scrypath/commit/fb327fa644a3485e5ac2025b245080e39145a5da))
* **dialyzer:** silence no_return on contract_drift halt path ([b516210](https://github.com/szTheory/scrypath/commit/b5162100fd1976d2b27898058c02ed2eec95a4ba))
* **oban:** carry Meilisearch URL and index_prefix in job payload ([49c3b75](https://github.com/szTheory/scrypath/commit/49c3b7530b0d59672fdfed1cc2c3a8f9884b21a1))
* **oban:** wait for Meilisearch tasks after worker writes ([8e1f15e](https://github.com/szTheory/scrypath/commit/8e1f15ee8996285c46288965db68dd3b30ae4909))
* **state:** restore v1.6 frontmatter; record phase 35 discuss ([2e096c5](https://github.com/szTheory/scrypath/commit/2e096c53445e8149683012744498a0881b9a8263))

## [0.3.3](https://github.com/szTheory/scrypath/compare/scrypath-v0.3.2...scrypath-v0.3.3) (2026-04-17)


### Bug Fixes

* **docs:** repair operator-support for ExDoc strict build ([352bbef](https://github.com/szTheory/scrypath/commit/352bbef399422317242caf5c2cada20c410f84ab))

## [0.3.2](https://github.com/szTheory/scrypath/compare/scrypath-v0.3.1...scrypath-v0.3.2) (2026-04-17)


### Miscellaneous Chores

* **main:** release 0.3.2 ([3695a8c](https://github.com/szTheory/scrypath/commit/3695a8c45b0a5fc99ba1b3cc3a291308e29c626d))

## [0.3.1](https://github.com/szTheory/scrypath/compare/scrypath-v0.3.0...scrypath-v0.3.1) (2026-04-17)


### Features

* **13:** add operator primitives ([36d9f65](https://github.com/szTheory/scrypath/commit/36d9f6577f9283811625b9f554f9d57ea11ee0a5))
* **14:** add operator mix tasks and guides ([079c2e2](https://github.com/szTheory/scrypath/commit/079c2e23479056f75b13c0c0e7f9264f52cd49bb))
* **15:** add verify.phase13 mix task ([1df12aa](https://github.com/szTheory/scrypath/commit/1df12aacaacae28033bfcc7976902ce900db3a5e))
* **16:** add verify.phase14 mix task ([09f8288](https://github.com/szTheory/scrypath/commit/09f82886c70702312d5559062995e05df62cdb03))
* **18-01:** register verify.workspace_clean and verify.release_parity in mix.exs ([020548b](https://github.com/szTheory/scrypath/commit/020548b7805b1a1575338c830a91eee7b1585b83))
* **18-02:** implement Mix.Tasks.Verify.WorkspaceClean (INFRA-01) ([0df164c](https://github.com/szTheory/scrypath/commit/0df164c3c5aa3ea50c5f6db361a47d4e6fe4e654))
* **18-03:** implement Mix.Tasks.Verify.ReleaseParity (INFRA-02) ([8e3cb4c](https://github.com/szTheory/scrypath/commit/8e3cb4c41c6f016b4b1f9a1acb31e15e763d0caf))
* **18-04:** swap 8 [@v4](https://github.com/v4) pins in ci.yml to Node-24-ready versions (INFRA-03) ([bf116d7](https://github.com/szTheory/scrypath/commit/bf116d7209fab0172f0e8a38470119c1ad0df803))
* **18-05:** wire verify.workspace_clean into ci.yml quality job (D-15) ([049fa57](https://github.com/szTheory/scrypath/commit/049fa579597af8a435c55eda4cccdef3bd30888d))
* **18-05:** wire verify.workspace_clean into publish-hex manual-recovery workflow (D-17) ([7b1332e](https://github.com/szTheory/scrypath/commit/7b1332e279d61be175c9185d534e01c0101e2be6))
* **18-05:** wire verify.workspace_clean into release-please publish-hex job (D-16) ([301e851](https://github.com/szTheory/scrypath/commit/301e851a468fc670289b25389d365360ce110671))
* **18-06:** add release-parity drift issue template ([0a26266](https://github.com/szTheory/scrypath/commit/0a26266abc6e2b59895af8a588dd1827e45dd1cb))
* **18-06:** wire release_parity + drift-issue steps into published-release monitor ([68c15ee](https://github.com/szTheory/scrypath/commit/68c15eeb6cb71a2e6adc523b37deeb98ac02caff))
* **18:** add release-parity gates + Node 20 CI cleanup ([80500de](https://github.com/szTheory/scrypath/commit/80500deec080041e982a5ed9a8e747be410066bb))
* **19:** relevance tuning, settings tasks, and CI hygiene ([6733348](https://github.com/szTheory/scrypath/commit/6733348a8d07f8d1f233a4f75da954ba7239717c))
* multi-index search, settings hot_apply, operator rollups, and verify gates ([c4efacc](https://github.com/szTheory/scrypath/commit/c4efacccc75c44979690bba3f8b5c9a49cef3203))
* **release:** pre-1.0 Release Please policy, post-publish parity, docs ([11335a8](https://github.com/szTheory/scrypath/commit/11335a8c591ee4db846595a3e5464dbb030b6d24))
* **search:** Faceting, facet filters, and faceted LiveView guide ([#6](https://github.com/szTheory/scrypath/issues/6)) ([87a479b](https://github.com/szTheory/scrypath/commit/87a479b75c8c1a9ba21535d50547d8cabbe79730))


### Bug Fixes

* **18:** remove stale duplicate Unreleased block from CHANGELOG (closes T-18-07-03) ([91b8a57](https://github.com/szTheory/scrypath/commit/91b8a577c24dd3bd4da6f2402e9ba05cb1a9c9e7))
* **credo:** split faceting validators to reduce complexity ([a318e52](https://github.com/szTheory/scrypath/commit/a318e52a177abebd792e46e569d6c723cdc539a0))
* **dialyzer:** drop unreachable validate_search_options! error clause ([2c303eb](https://github.com/szTheory/scrypath/commit/2c303eb87e4ba30981bd2c129e20252954cdb7e0))
* **release:** unblock 0.3.0 publish gate ([13f1789](https://github.com/szTheory/scrypath/commit/13f1789029ccf0e6d41e8e8309c6aa9250d7e4dc))

## [0.3.0](https://github.com/szTheory/scrypath/compare/scrypath-v0.2.0...scrypath-v0.3.0) (2026-04-17)


### Features

* **06-03:** add release automation baseline ([82306a8](https://github.com/szTheory/scrypath/commit/82306a899f026a93640522e96e00a024ad2e5c49))
* **06-03:** tighten package metadata and release gate ([226bbf4](https://github.com/szTheory/scrypath/commit/226bbf403b1115bef38eb2efa214e61df395199d))
* **08-02:** add shared empty-batch no-op handling ([1058269](https://github.com/szTheory/scrypath/commit/1058269c74cef4f366567859a908b4d0d08b7643))
* **08-03:** add phase 8 verification command ([0cac567](https://github.com/szTheory/scrypath/commit/0cac56711a6766af802affb59bb523eb2e7d5f29))
* **10-01:** add phase 10 release gate ([4ffd567](https://github.com/szTheory/scrypath/commit/4ffd567788f24cb2d92ccc4897b3031acdc39aa7))
* **11-02:** add clean consumer smoke verification ([41fa6f8](https://github.com/szTheory/scrypath/commit/41fa6f809ad86c87812bb4f539b68343371b3f8b))
* **11-02:** enforce the phase 11 release contract ([7a34f44](https://github.com/szTheory/scrypath/commit/7a34f446836228320a891523a1c2f55b3a94fa28))
* **11-public-release-contract-01:** add phase 11 release alignment gate ([f778312](https://github.com/szTheory/scrypath/commit/f778312453fcdfca15e9e2f3dbea7dccca068a6c))
* **12-01:** add internal operations seam contracts ([6f9e13f](https://github.com/szTheory/scrypath/commit/6f9e13f31ee0ec70b13889ae16f2d44af11bd688))
* **12-02:** move sync orchestration onto the operations seam ([a4abdd6](https://github.com/szTheory/scrypath/commit/a4abdd6db0e5295fca156410e2fa130aeec39147))
* **12-02:** wire seam-owned adapter task references ([fc1471f](https://github.com/szTheory/scrypath/commit/fc1471fe72327deb6cb52d88fad68d71ec8b8285))
* **12-03:** move backfill and reindex onto seam results ([2b2eaa0](https://github.com/szTheory/scrypath/commit/2b2eaa09958d491a0b0f4876586a1888fc795f4b))
* **13-01:** add root sync status operator API ([8c2ccae](https://github.com/szTheory/scrypath/commit/8c2ccaec3015fce34907de8682ad7acaeb1199be))
* **13-01:** tighten status inspection seam coverage ([0017732](https://github.com/szTheory/scrypath/commit/00177329892568831528db302a5f4efc978d4852))


### Bug Fixes

* **06-04:** harden release-quality public contracts ([4e1eb59](https://github.com/szTheory/scrypath/commit/4e1eb59393575f487adbbbf1ace35854e7d28794))
* **06-04:** lock phoenix json pagination example ([5f73cf2](https://github.com/szTheory/scrypath/commit/5f73cf2b317f0db9ad73838e4f589a623f0a1b06))
* **06:** restore readme operational wording contract ([cfb51ce](https://github.com/szTheory/scrypath/commit/cfb51cee0702f488750dd6347d5eb8a63f03554d))
* **08-01:** harden meilisearch task normalization ([8db7129](https://github.com/szTheory/scrypath/commit/8db7129b4be33af4038ed87ed2cfe0c320ad7212))
* **12:** harden seam wait normalization ([aa9f179](https://github.com/szTheory/scrypath/commit/aa9f17952a8697660673ddb548129e4279a032d0))

## [0.2.0](https://github.com/szTheory/scrypath/compare/scrypath-v0.1.0...scrypath-v0.2.0) (2026-04-17)


### Features

* **06-03:** add release automation baseline ([82306a8](https://github.com/szTheory/scrypath/commit/82306a899f026a93640522e96e00a024ad2e5c49))
* **06-03:** tighten package metadata and release gate ([226bbf4](https://github.com/szTheory/scrypath/commit/226bbf403b1115bef38eb2efa214e61df395199d))
* **08-02:** add shared empty-batch no-op handling ([1058269](https://github.com/szTheory/scrypath/commit/1058269c74cef4f366567859a908b4d0d08b7643))
* **08-03:** add phase 8 verification command ([0cac567](https://github.com/szTheory/scrypath/commit/0cac56711a6766af802affb59bb523eb2e7d5f29))
* **10-01:** add phase 10 release gate ([4ffd567](https://github.com/szTheory/scrypath/commit/4ffd567788f24cb2d92ccc4897b3031acdc39aa7))
* **11-02:** add clean consumer smoke verification ([41fa6f8](https://github.com/szTheory/scrypath/commit/41fa6f809ad86c87812bb4f539b68343371b3f8b))
* **11-02:** enforce the phase 11 release contract ([7a34f44](https://github.com/szTheory/scrypath/commit/7a34f446836228320a891523a1c2f55b3a94fa28))
* **11-public-release-contract-01:** add phase 11 release alignment gate ([f778312](https://github.com/szTheory/scrypath/commit/f778312453fcdfca15e9e2f3dbea7dccca068a6c))
* **12-01:** add internal operations seam contracts ([6f9e13f](https://github.com/szTheory/scrypath/commit/6f9e13f31ee0ec70b13889ae16f2d44af11bd688))
* **12-02:** move sync orchestration onto the operations seam ([a4abdd6](https://github.com/szTheory/scrypath/commit/a4abdd6db0e5295fca156410e2fa130aeec39147))
* **12-02:** wire seam-owned adapter task references ([fc1471f](https://github.com/szTheory/scrypath/commit/fc1471fe72327deb6cb52d88fad68d71ec8b8285))
* **12-03:** move backfill and reindex onto seam results ([2b2eaa0](https://github.com/szTheory/scrypath/commit/2b2eaa09958d491a0b0f4876586a1888fc795f4b))
* **13-01:** add root sync status operator API ([8c2ccae](https://github.com/szTheory/scrypath/commit/8c2ccaec3015fce34907de8682ad7acaeb1199be))
* **13-01:** tighten status inspection seam coverage ([0017732](https://github.com/szTheory/scrypath/commit/00177329892568831528db302a5f4efc978d4852))


### Bug Fixes

* **06-04:** harden release-quality public contracts ([4e1eb59](https://github.com/szTheory/scrypath/commit/4e1eb59393575f487adbbbf1ace35854e7d28794))
* **06-04:** lock phoenix json pagination example ([5f73cf2](https://github.com/szTheory/scrypath/commit/5f73cf2b317f0db9ad73838e4f589a623f0a1b06))
* **06:** restore readme operational wording contract ([cfb51ce](https://github.com/szTheory/scrypath/commit/cfb51cee0702f488750dd6347d5eb8a63f03554d))
* **08-01:** harden meilisearch task normalization ([8db7129](https://github.com/szTheory/scrypath/commit/8db7129b4be33af4038ed87ed2cfe0c320ad7212))
* **12:** harden seam wait normalization ([aa9f179](https://github.com/szTheory/scrypath/commit/aa9f17952a8697660673ddb548129e4279a032d0))
