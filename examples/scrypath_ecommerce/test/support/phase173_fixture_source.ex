defmodule ScrypathEcommerce.Phase173PartialSchema do
  use Ecto.Schema

  use Scrypath,
    fields: [:title],
    filterable: [],
    sortable: []

  embedded_schema do
    field(:title, :string)
  end
end

defmodule ScrypathEcommerce.Phase173RetryingSchema do
  use Ecto.Schema

  use Scrypath,
    fields: [:title],
    filterable: [],
    sortable: []

  embedded_schema do
    field(:title, :string)
  end
end

defmodule ScrypathEcommerce.Phase173PendingSchema do
  use Ecto.Schema

  use Scrypath,
    fields: [:title],
    filterable: [],
    sortable: []

  embedded_schema do
    field(:title, :string)
  end
end

defmodule ScrypathEcommerce.Phase173ClearSchema do
  use Ecto.Schema

  use Scrypath,
    fields: [:title],
    filterable: [],
    sortable: []

  embedded_schema do
    field(:title, :string)
  end
end

defmodule ScrypathEcommerce.Phase173VeryLongSchemaIdentifierForNarrowOperatorDisplays do
  use Ecto.Schema

  use Scrypath,
    fields: [:title],
    filterable: [],
    sortable: []

  embedded_schema do
    field(:title, :string)
  end
end

defmodule ScrypathEcommerce.Phase173FixtureSource do
  @moduledoc false

  @snapshot "2026-10-06T13:18:42.318-04:00"
  @task_finished "2026-10-04T13:02:05.123456-04:00"
  @queue_completed "2026-10-05T11:12:13.456-04:00"

  def fixture(params) do
    scenario = normalize_scenario(params["scenario"])

    %{
      scenario: scenario,
      allowlist: allowlist(scenario),
      scrypath_opts: scrypath_opts(scenario),
      snapshot_at: snapshot_at()
    }
  end

  defmodule FailedTaskClient do
    def tasks(_filters, _config), do: {:error, :phase173_backend_unavailable}
  end

  defmodule FailedJobReader do
    def list_jobs(_schema, _config), do: {:error, :phase173_queue_unavailable}
  end

  def fail_refresh(opts), do: Keyword.put(opts, :meilisearch_client, FailedTaskClient)

  # Every index exists, and a prepared one is newer than its live index.
  def get_index(index, _config) do
    day = if String.ends_with?(index, "__reindex"), do: "02", else: "01"
    {:ok, %{"uid" => index, "createdAt" => "2026-01-#{day}T00:00:00Z"}}
  end

  def tasks(filters, config) do
    case Keyword.get(config, :meilisearch_tasks, []) do
      {:error, _reason} = error ->
        error

      tasks when is_list(tasks) ->
        index_uids = Keyword.get(filters, :index_uids, [])

        if "phase173_phase173_partial_schema" in index_uids do
          {:error, :phase173_backend_unavailable}
        else
          statuses = String.split(filters[:statuses] || "", ",")

          matching =
            tasks
            |> Enum.filter(fn task ->
              task["indexUid"] in index_uids and
                (statuses == [""] or task["status"] in statuses)
            end)
            |> Enum.sort_by(& &1["uid"], :desc)

          limit = Keyword.get(filters, :limit, length(matching))
          results = Enum.take(matching, limit)
          next = if length(matching) > limit, do: Enum.at(matching, limit)["uid"]
          {:ok, %{results: results, next: next}}
        end
    end
  end

  # The `all-statuses` scenario tags each job with the schema it belongs to so every row can
  # show its own queue state. Jobs of every other scenario carry no tag and pass through
  # untouched, exactly as before.
  def list_jobs(schema, config) do
    case Keyword.get(config, :oban_jobs, []) do
      {:error, _reason} = error -> error
      jobs when is_list(jobs) -> {:ok, Enum.filter(jobs, &job_visible_to?(&1, schema))}
    end
  end

  defp job_visible_to?(%{phase173_schema: owner}, schema), do: owner == schema
  defp job_visible_to?(_job, _schema), do: true

  defp normalize_scenario(scenario)
       when scenario in [
              "healthy",
              "failed",
              "unavailable",
              "empty-history",
              "cut-history",
              "unknown",
              "empty",
              "partial",
              "long",
              "invalid-time",
              "queue-unused",
              "refresh-failure",
              "refresh-disabled",
              "processing",
              "backend-failed",
              "retrying",
              "completed",
              "all-statuses"
            ],
       do: scenario

  defp normalize_scenario(_scenario), do: "healthy"

  defp allowlist("empty"), do: []

  defp allowlist("partial"),
    do: [ScrypathEcommerce.Catalog.Product, ScrypathEcommerce.Phase173PartialSchema]

  defp allowlist("long"),
    do: [
      ScrypathEcommerce.Catalog.Product,
      ScrypathEcommerce.Phase173VeryLongSchemaIdentifierForNarrowOperatorDisplays
    ]

  # One row per sync status plus one whose source cannot be read (the partial schema).
  defp allowlist("all-statuses"),
    do: [
      ScrypathEcommerce.Catalog.Product,
      ScrypathEcommerce.Phase173RetryingSchema,
      ScrypathEcommerce.Phase173PendingSchema,
      ScrypathEcommerce.Phase173ClearSchema,
      ScrypathEcommerce.Phase173PartialSchema
    ]

  defp allowlist(_scenario), do: [ScrypathEcommerce.Catalog.Product]

  defp scrypath_opts(scenario) do
    [
      backend: Scrypath.Meilisearch,
      sync_mode: if(scenario == "queue-unused", do: :manual, else: :oban),
      oban: Oban,
      oban_queue: :default,
      index_prefix: "phase173",
      meilisearch_url: "http://phase173.invalid",
      meilisearch_client: if(scenario == "unavailable", do: FailedTaskClient, else: __MODULE__),
      task_history_limit: if(scenario == "cut-history", do: 1, else: 1_000),
      meilisearch_tasks: tasks_for(scenario),
      oban_inspector: if(scenario == "unknown", do: FailedJobReader, else: __MODULE__),
      oban_jobs: jobs_for(scenario)
    ]
  end

  # These fixed snapshots demonstrate transient states without pausing a live backend.
  defp tasks_for("processing") do
    [
      task(840, "succeeded", "phase173_product", @task_finished),
      task(845, "processing", "phase173_product", nil),
      task(846, "enqueued", "phase173_product", nil)
    ]
  end

  defp tasks_for("backend-failed") do
    [
      task(847, "failed", "phase173_product", @snapshot)
      |> Map.put("error", %{
        "code" => "missing_document_id",
        "message" => "Document is missing its id field."
      })
    ]
  end

  defp tasks_for("retrying"), do: [task(840, "succeeded", "phase173_product", @task_finished)]
  defp tasks_for("completed"), do: [task(848, "succeeded", "phase173_product", @snapshot)]

  defp tasks_for("empty"), do: []
  defp tasks_for("empty-history"), do: []

  defp tasks_for("cut-history") do
    [
      task(860, "failed", "phase173_product", @task_finished),
      task(859, "failed", "phase173_product", @task_finished)
    ]
  end

  defp tasks_for("unavailable"), do: []

  defp tasks_for("failed") do
    [task(841, "failed", "phase173_product", @task_finished)]
  end

  defp tasks_for("unknown"), do: [task(842, "succeeded", "phase173_product", @task_finished)]

  defp tasks_for("partial") do
    [
      task(843, "succeeded", "phase173_product", @task_finished),
      task(844, "succeeded", "phase173_phase173_partial_schema", @task_finished)
    ]
  end

  defp tasks_for("long") do
    long_index =
      Scrypath.Meilisearch.index_name(
        ScrypathEcommerce.Phase173VeryLongSchemaIdentifierForNarrowOperatorDisplays,
        index_prefix: "phase173"
      )

    [
      task(9_876_543_210, "succeeded", "phase173_product", @task_finished),
      task(9_876_543_211, "succeeded", long_index, @task_finished)
    ]
  end

  defp tasks_for("invalid-time") do
    [task(905, "succeeded", "phase173_product", "not-a-timestamp")]
  end

  # Failed: the catalog product. Pending: an enqueued task on the pending schema. The retrying
  # and clear schemas have no backend tasks; the partial schema errors in `tasks/2`.
  defp tasks_for("all-statuses") do
    [
      task(849, "failed", "phase173_product", @task_finished),
      task(850, "enqueued", index_uid(ScrypathEcommerce.Phase173PendingSchema), nil),
      task(851, "succeeded", index_uid(ScrypathEcommerce.Phase173RetryingSchema), @task_finished),
      task(852, "succeeded", index_uid(ScrypathEcommerce.Phase173ClearSchema), @task_finished)
    ]
  end

  defp tasks_for(_scenario) do
    [task(840, "succeeded", "phase173_product", @task_finished)]
  end

  defp jobs_for("processing") do
    jobs_for("healthy") ++
      [
        %{
          id: 910,
          state: "executing",
          worker: "Scrypath.Oban.UpsertWorker",
          queue: "scrypath_sync"
        }
      ]
  end

  defp jobs_for("retrying") do
    jobs_for("healthy") ++
      [
        %{
          id: 911,
          state: "retryable",
          worker: "Scrypath.Oban.UpsertWorker",
          queue: "scrypath_sync",
          attempted_at: "2026-10-06T13:17:42-04:00",
          scheduled_at: "2026-10-06T13:19:42-04:00"
        }
      ]
  end

  defp jobs_for("completed") do
    [
      %{
        id: 912,
        state: "completed",
        worker: "Scrypath.Oban.UpsertWorker",
        queue: "scrypath_sync",
        completed_at: @snapshot
      }
    ]
  end

  defp jobs_for("empty"), do: []

  defp jobs_for("failed") do
    [
      %{
        id: 902,
        state: "discarded",
        worker: "ScrypathEcommerce.Phase173FixtureWorker",
        queue: "default"
      }
    ]
  end

  defp jobs_for("unknown"), do: []

  defp jobs_for("partial") do
    [
      %{
        id: 903,
        state: "completed",
        worker: "ScrypathEcommerce.Phase173FixtureWorker",
        queue: "default",
        completed_at: @queue_completed
      }
    ]
  end

  defp jobs_for("long") do
    [
      %{
        id: 904,
        state: "completed",
        worker: String.duplicate("Phase173FixtureWorker", 12),
        queue: "default",
        completed_at: @queue_completed
      }
    ]
  end

  defp jobs_for("invalid-time") do
    [
      %{
        id: 906,
        state: "completed",
        worker: "ScrypathEcommerce.Phase173FixtureWorker",
        queue: "default",
        completed_at: "not-a-timestamp"
      }
    ]
  end

  defp jobs_for("all-statuses") do
    [
      %{
        id: 913,
        state: "retryable",
        worker: "Scrypath.Oban.UpsertWorker",
        queue: "scrypath_sync",
        attempted_at: "2026-10-06T13:17:42-04:00",
        scheduled_at: "2026-10-06T13:19:42-04:00",
        phase173_schema: ScrypathEcommerce.Phase173RetryingSchema
      }
    ]
  end

  defp jobs_for(_scenario) do
    [
      %{
        id: 901,
        state: "completed",
        worker: "ScrypathEcommerce.Phase173FixtureWorker",
        queue: "default",
        completed_at: @queue_completed
      }
    ]
  end

  defp index_uid(schema),
    do: Scrypath.Meilisearch.index_name(schema, index_prefix: "phase173")

  defp task(uid, status, index_uid, finished_at) do
    %{
      "uid" => uid,
      "status" => status,
      "type" => "documentAdditionOrUpdate",
      "indexUid" => index_uid,
      "finishedAt" => finished_at
    }
  end

  defp snapshot_at do
    {:ok, datetime, _offset} = DateTime.from_iso8601(@snapshot)
    datetime
  end
end
