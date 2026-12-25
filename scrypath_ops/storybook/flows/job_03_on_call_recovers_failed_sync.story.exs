defmodule ScrypathOps.Catalog.Stories.Flows.Job03OnCallRecoversFailedSync do
  # JOB-03 (Search looks unhealthy or sync work fails), the paged on-call engineer (ROLE-OPS), on
  # Shopadelic data: the walk from an unhealthy Search health row to a verified retry. Each frame is
  # one step of the walk, rendered by `ScrypathOps.Catalog.FlowScreens` over the real screen
  # components; the journey test is the proof each variation names in `provenance/0`. The sidebar
  # label comes from `_flows.index.exs`; the file name keeps the job id because the contract test
  # requires it.
  #
  # Every screen is a static render: buttons and links do nothing here. `variations/0` runs when the
  # storybook backend compiles with no application started, so it only calls pure code.
  use PhoenixStorybook.Story, :component

  alias Scrypath.Operator.FailedSyncWorkInspection
  alias ScrypathOps.Catalog.FlowScreens
  alias ScrypathOps.Catalog.Provenance
  alias ScrypathOps.FailedSyncView
  alias ScrypathOps.Posture
  alias ScrypathOps.RecoveryView

  @journey "Mounted scrypath_ops/test/scrypath_ops_web/live/catalog_journey_test.exs"

  # The flow's page header (summary and walk steps) is the doc on this wrapper; the screen stories
  # keep the components' own docs.
  def function, do: &FlowScreens.job_03_on_call_recovers_failed_sync/1
  def container, do: ScrypathOps.Catalog.Frames.screen()
  def job, do: "JOB-03"

  def covers, do: [ScrypathOpsWeb.PostureLive, ScrypathOpsWeb.FailedSyncLive]

  # What each variation claims, for the contract test; the storybook does not print it.
  def provenance do
    Provenance.table([
      {:shopadelic_failed_journey_find_schema, "Shopadelic", @journey},
      {:shopadelic_failed_journey_read_work, "Shopadelic", @journey},
      {:shopadelic_failed_journey_retry, "Shopadelic", @journey},
      {:shopadelic_failed_journey_follow_retry, "Shopadelic", @journey},
      {:shopadelic_failed_journey_confirm, "Shopadelic", @journey}
    ])
  end

  def variations do
    now = ScrypathFixtures.preview_epoch()
    scenario = ScrypathFixtures.Scenarios.get!(:shopadelic_failed_journey, now)
    {loads, scope} = loads_and_scope(scenario)
    entry = loads |> FailedSyncView.all_rows() |> Enum.find(&(&1.id == 101))
    summary = posture(scenario, now)

    [
      variation(
        :shopadelic_failed_journey_find_schema,
        "Find the failing schema",
        "Search is unhealthy. The engineer needs to know which schema is behind it and whether jobs or Meilisearch tasks failed. The page says Failed, names the schema, and points to its failed sync work.",
        %{
          step: :find_schema,
          mount_path: "/ops",
          flash: %{},
          shell: :ops,
          page_title: "Search health",
          summary: summary,
          rows: Posture.sort_by_urgency(summary.rows),
          now: now
        }
      ),
      variation(
        :shopadelic_failed_journey_read_work,
        "Read the failed sync",
        "Before retrying, the engineer needs to know what failed and what can be retried. The error and last attempt explain each item; Retry appears only where it can work.",
        failed_sync_attributes(loads, scope, %{}, %{}, now, :read_work)
      ),
      variation(
        :shopadelic_failed_journey_retry,
        "Retry the sync job",
        "The engineer decides the failed job is safe to retry. Retry queued confirms a new job and keeps the original failure on record.",
        failed_sync_attributes(
          loads,
          scope,
          %{FailedSyncView.row_key(entry) => receipt(now)},
          %{"info" => "Retry queued · queue job 991"},
          now,
          :retry
        )
      ),
      variation(
        :shopadelic_failed_journey_follow_retry,
        "Follow up on the retry",
        "A queued retry is not proof it worked. The engineer follows it to Sync and index and checks that it reached Meilisearch and the right index.",
        %{step: :follow_retry, view: recovery_view(:accepted, now), now: now, mount_path: "/ops"}
      ),
      variation(
        :shopadelic_failed_journey_confirm,
        "Confirm the products are searchable",
        "The engineer needs proof the records are searchable again. Document freshness shows Recovery verified and the expected documents in the active index.",
        %{step: :confirm, view: recovery_view(:verified, now), now: now, mount_path: "/ops"}
      )
    ]
  end

  defp variation(id, description, note, attributes) do
    %Variation{id: id, description: description, note: note, attributes: attributes}
  end

  defp failed_sync_attributes(loads, scope, receipts, flash, now, step) do
    %{
      step: step,
      view: FailedSyncView.build(loads, scope, receipts, now),
      mount_path: "/ops",
      flash: flash,
      shell: :ops,
      page_title: "Failed sync work",
      last_refresh_at: now
    }
  end

  # The same loads `ScrypathOpsWeb.FailedSyncLive` keeps: one result per allowlisted schema, with the
  # Oban and Meilisearch reads replaced by direct `Scrypath.failed_sync_work/2` calls.
  defp loads_and_scope(scenario) do
    opts = Keyword.put(scenario.scrypath_opts, :reason_class_counts, true)

    loads =
      for mod <- scenario.allowlist do
        {:ok, %FailedSyncWorkInspection{entries: entries}} = Scrypath.failed_sync_work(mod, opts)
        {mod, {:ok, entries}}
      end

    scope = %{
      error: nil,
      allowlist: scenario.allowlist,
      schema_filter: [],
      cause_filter: [],
      delete_confirmation: nil
    }

    {loads, scope}
  end

  # The same three-way input `Posture.summary/4` hands to `Posture.build/3`, with the scan replaced
  # by direct `Posture.observe/2` calls.
  defp posture(scenario, now) do
    input =
      cond do
        scenario.allowlist == [] ->
          :unconfigured

        not Keyword.has_key?(scenario.scrypath_opts, :backend) ->
          :missing_backend

        true ->
          for mod <- scenario.allowlist,
              do:
                {mod,
                 Posture.observe(
                   mod,
                   ScrypathOps.Catalog.DiagnosisFixture.options(scenario.scrypath_opts)
                 )}
      end

    Posture.build(input, now, nil)
  end

  # The observer's view of the retry: queued as job 991, then verified against Meilisearch task 44
  # and the documents the retry was expected to write.
  defp recovery_view(:accepted, now) do
    {:ok, view} =
      RecoveryView.build(%{
        schema: ScrypathFixtures.Shopadelic.Product,
        handle: "catalog-preview-handle",
        status: :accepted,
        evidence: %{
          replacement_job: 991,
          attempt: 1,
          task_uid: nil,
          index: "shopadelic_product"
        },
        document_observation: nil,
        error: nil,
        checked_at: now,
        loading?: false
      })

    view
  end

  defp recovery_view(:verified, now) do
    checked_at = DateTime.add(now, -120, :second)

    {:ok, view} =
      RecoveryView.build(%{
        schema: ScrypathFixtures.Shopadelic.Product,
        handle: "catalog-preview-handle",
        status: :verified,
        evidence: %{
          replacement_job: 991,
          attempt: 1,
          task_uid: 44,
          index: "shopadelic_product"
        },
        document_observation: %{
          state: :verified,
          reason: nil,
          checked_at: checked_at,
          operation: :upsert,
          index: "shopadelic_product",
          expected_ids: ["SPD-2041", "SPD-2042"]
        },
        error: nil,
        checked_at: checked_at,
        loading?: false
      })

    view
  end

  # A receipt shaped as the LiveView stores it after a retry is accepted: the replacement job the
  # journey sees (991), registered for observation so the page links to Sync and index.
  defp receipt(now) do
    %{
      replacement_job: 991,
      attempt: 1,
      operation: :upsert,
      schema: "Elixir.ScrypathFixtures.Shopadelic.Product",
      index: "shopadelic_product",
      backend: "Elixir.Scrypath.Meilisearch",
      source_failure: %{id: 101, task_uid: nil, index: nil, operation: :upsert},
      accepted_result: %{job_id: 991},
      generation: 0,
      created_at: now,
      handle: "catalog-preview-handle",
      state: :accepted,
      checked_at: now
    }
  end
end
