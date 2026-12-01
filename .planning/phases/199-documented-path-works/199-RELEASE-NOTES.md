# Release notes draft for 0.4.0

Two texts: the pull request body, and the upgrade notes for the changelog.

## Pull request body

Title: `fix: make the documented search path work and report sync state truthfully`

Following the published guides against a secured Meilisearch now gives working filtered and sorted search. Status, failed work, reconcile and reindex now say what they actually know about the Oban queue, long task histories and which index holds the newer data. `Scrypath.apply_settings/2` is new.

A managed reindex now removes the prepared index left by an earlier run when it is no newer than the live index. To do that safely it creates a short-lived, empty claim index named `<live>__reindex__claim_<number>`, which only one run can create. Three consequences: the claim index is visible while the cleanup runs; an API key limited to exact index names cannot create it, so a rerun refuses as it did before; and when a run crashes, or the outcome of the delete is unknown, the leftover stays until you delete it and the claim index by hand.

Not fixed here: promoting a prepared index while a reindex is still running puts older data live. Promote only after your reindex call has returned.

Read the upgrade notes in the changelog before upgrading. Run reindex with cutover, and promotion, with an API key whose index list is `*`: Meilisearch 1.15 does not show an index swap task to a key that is limited to specific indexes.

BEGIN_COMMIT_OVERRIDE
fix(docs): make the golden path work against a keyed Meilisearch, with filtered and newest-first search
fix(settings): send the fields declared in sortable to Meilisearch
fix(settings): compare unordered settings as sets and atoms as strings, so atom ranking rules no longer fail a managed reindex
fix(settings): name commands that exist in the settings drift message
feat(settings): add Scrypath.apply_settings/2 to create the index if needed, apply its settings and wait
fix(operator): read the Oban queue in oban mode, or say that it was not observed
fix(operator): retry the retryable row when a Meilisearch task and an Oban job share an id
fix(operator): succeed past 1,000 tasks by reading each status separately, and flag a partial history
fix(operator): report a task history the API key cannot see as an error instead of an empty one
fix(sync): send the schema document id as the primary key on every document write
fix(reindex): create the live index on a first managed reindex
fix(reindex): remove an older leftover prepared index so that a managed reindex works a second time
fix(operator): report reconcile cutover by index age and count only tasks of the current prepared index
fix(operator): stop recommending a reindex from reconcile
fix(ops): stop offering to promote a prepared index that is not newer than the live index
fix(ops): block promotion while the Oban queue was not read, and warn instead on an unsupported Oban engine
fix(ops): say when the queue or the task history could not be read
Release-As: 0.4.0
END_COMMIT_OVERRIDE

## Changelog upgrade notes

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
