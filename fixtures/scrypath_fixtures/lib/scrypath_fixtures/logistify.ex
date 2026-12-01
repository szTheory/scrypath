defmodule ScrypathFixtures.Logistify do
  @moduledoc """
  Logistify scenarios. Logistify is a fictional freight-tracking product; the data is for
  development and tests only.

  Fictional adopter: Scrypath-owned data, no records copied from any other project.

  Four named states, built from raw wire shapes only, so the real `Scrypath.sync_status/2` and
  `Scrypath.failed_sync_work/2` do the normalizing:

    * `:deep_queue` is a busy but healthy install: a long Oban queue and a few enqueued
      Meilisearch tasks, with nothing failed. It is read as pending work.
    * `:steady` is a quiet healthy install: a few hundred succeeded tasks, only completed jobs,
      nothing waiting and nothing failed. It is read as clear.
    * `:long_history` is a stress variation and never ordinary data. Its index holds more
      succeeded tasks than the 1,000 of each status Scrypath reads, with nothing waiting and
      nothing failed, so `Scrypath.sync_status/2` answers `:ok` and says the history is partial
      (`truncated?: true`, no list named). A partial history is normal on a busy index and no
      screen shows it as a warning.
    * `:unreadable_backend` is a stress variation: Meilisearch cannot be reached, so
      `Scrypath.sync_status/2` and `Scrypath.failed_sync_work/2` return
      `{:error, {:transport_error, :econnrefused}}`. It is the screens' "could not be checked"
      state.
  """

  alias ScrypathFixtures.AppliedSettings
  alias ScrypathFixtures.Bulk
  alias ScrypathFixtures.FakeMeilisearchClient
  alias ScrypathFixtures.FakeObanInspector
  alias ScrypathFixtures.Logistify.Shipment
  alias ScrypathFixtures.Meili
  alias ScrypathFixtures.ObanJob
  alias ScrypathFixtures.Scenario

  # Scrypath has no default Oban queue (`oban_queue` defaults to nil and is required for
  # `sync_mode: :oban`; research N10), so the queue name is Logistify's own choice.
  @queue :logistify_sync

  @index_prefix "logistify"

  # The seed of the ordinary shipment records `ScrypathFixtures.Bulk` picks (the Phase 196 number).
  @bulk_seed 196

  # Every ordinary Logistify state reads clean: nothing failed, applied settings equal the schema.
  @clean_expect %{
    sync_status: :ok,
    failed_sync_work: :ok,
    index_contract_drift: :ok,
    posture: %{state: :ok, headline: "No sync failures found"}
  }

  @type state :: :deep_queue | :steady | :long_history | :unreadable_backend

  @doc "The state names `scenario/2` builds."
  @spec states() :: [state()]
  def states, do: [:deep_queue, :steady, :long_history, :unreadable_backend]

  @doc "Builds one named Logistify scenario at `now`."
  @spec scenario(state(), keyword()) :: Scenario.t()
  def scenario(:deep_queue, now: %DateTime{} = now) do
    {index, max_attempts} = context()

    build(now, %{
      id: :logistify_deep_queue,
      label: "Logistify shipments, deep queue (fictional)",
      kind: :ordinary,
      tasks: deep_queue_tasks(now, index),
      jobs: deep_queue_jobs(now, index, max_attempts),
      expect: @clean_expect
    })
  end

  def scenario(:steady, now: %DateTime{} = now) do
    {index, max_attempts} = context()

    build(now, %{
      id: :logistify_steady,
      label: "Logistify shipments, steady (fictional)",
      kind: :ordinary,
      tasks: steady_tasks(now, index),
      jobs: steady_jobs(now, index, max_attempts),
      expect: @clean_expect
    })
  end

  def scenario(:long_history, now: %DateTime{} = now) do
    {index, max_attempts} = context()

    build(now, %{
      id: :logistify_long_history,
      label: "Logistify shipments, stress: long task history, read in part (fictional)",
      kind: :stress,
      tasks: long_history_tasks(now, index),
      jobs: steady_jobs(now, index, max_attempts),
      expect: @clean_expect
    })
  end

  def scenario(:unreadable_backend, now: %DateTime{} = now) do
    {index, max_attempts} = context()

    build(now, %{
      id: :logistify_unreadable_backend,
      label: "Logistify shipments, stress: search backend unreachable (fictional)",
      kind: :stress,
      tasks: {:error, {:transport_error, :econnrefused}},
      jobs: deep_queue_jobs(now, index, max_attempts),
      expect: %{
        sync_status: {:error, :transport_error},
        failed_sync_work: {:error, :transport_error},
        index_contract_drift: :ok,
        posture: %{state: :degraded, headline: "Search health could not be fully checked"}
      }
    })
  end

  defp base_opts do
    [
      backend: Scrypath.Meilisearch,
      sync_mode: :oban,
      oban_queue: @queue,
      index_prefix: @index_prefix,
      # RFC 2606: the .invalid top-level domain never resolves.
      meilisearch_url: AppliedSettings.url(:logistify),
      meilisearch_client: FakeMeilisearchClient,
      oban_inspector: FakeObanInspector
    ]
  end

  # The index name and `max_attempts` come from Scrypath's own naming and config, not literals.
  defp context do
    runtime_config = base_opts() |> Scenario.runtime_opts() |> Scrypath.Config.resolve!()

    {Scrypath.Meilisearch.index_name(Shipment, index_prefix: @index_prefix),
     Scrypath.Config.oban_max_attempts(runtime_config)}
  end

  defp build(now, %{id: id, label: label, kind: kind, tasks: tasks, jobs: jobs, expect: expect}) do
    %Scenario{
      id: id,
      adopter: :logistify,
      label: label,
      kind: kind,
      now: now,
      allowlist: [Shipment],
      scrypath_opts: base_opts() ++ [meilisearch_tasks: tasks, oban_jobs: jobs],
      expect: expect
    }
  end

  # 300 succeeded tasks over the last day: a quiet install with nothing waiting.
  defp steady_tasks(now, index) do
    for n <- 1..300 do
      Meili.task(%{
        type: "documentAdditionOrUpdate",
        status: "succeeded",
        uid: n,
        index_uid: index,
        now: now,
        enqueued_ago: 86_400 - n * 280 + 3
      })
    end
  end

  # Forty completed upserts and nothing else: no queue depth, no retries, no failures.
  defp steady_jobs(now, index, max_attempts) do
    for n <- 1..40 do
      job(now, index, max_attempts, n, "completed", :upsert, ago: 3_600 - n * 80, attempt: 1)
    end
  end

  # 1,200 succeeded tasks: more than the 1,000 of one status Scrypath reads, so that window stops
  # with `next` set. This is stress data, never part of an ordinary state.
  defp long_history_tasks(now, index) do
    for n <- 1..1_200 do
      Meili.task(%{
        type: "documentAdditionOrUpdate",
        status: "succeeded",
        uid: n,
        index_uid: index,
        now: now,
        enqueued_ago: (1_200 - n) * 90 + 30
      })
    end
  end

  # 640 succeeded tasks spread over the last day and 7 waiting. Each status stays under
  # Scrypath's 1,000-task read limit, so the history is read in full; a longer one is the
  # separate `:long_history` stress case.
  defp deep_queue_tasks(now, index) do
    succeeded =
      for n <- 1..640 do
        Meili.task(%{
          type: "documentAdditionOrUpdate",
          status: "succeeded",
          uid: n,
          index_uid: index,
          now: now,
          enqueued_ago: 86_400 - n * 120 + 3
        })
      end

    waiting =
      for n <- 641..647 do
        Meili.task(%{
          type: "documentAdditionOrUpdate",
          status: "enqueued",
          uid: n,
          index_uid: index,
          now: now,
          enqueued_ago: (648 - n) * 30
        })
      end

    succeeded ++ waiting
  end

  # 180 available upserts, 12 scheduled deletes (in the future) and 3 executing upserts on their
  # first attempt: 195 jobs in the queue and none failed or retrying.
  defp deep_queue_jobs(now, index, max_attempts) do
    available =
      for n <- 1..180 do
        job(now, index, max_attempts, n, "available", :upsert, ago: 600 - n)
      end

    scheduled =
      for n <- 181..192 do
        job(now, index, max_attempts, n, "scheduled", :delete,
          ago: 60,
          scheduled_in: 900 + n
        )
      end

    executing =
      for n <- 193..195 do
        job(now, index, max_attempts, n, "executing", :upsert, ago: 20, attempt: 1)
      end

    available ++ scheduled ++ executing
  end

  defp job(now, index, max_attempts, id, state, role, opts) do
    operation = if role == :delete, do: "delete", else: "upsert"
    # Two ordinary shipments per job, picked by `Bulk` so the ids are the ones its records carry.
    document_ids = [
      Bulk.row(:shipment, @bulk_seed, id).id,
      Bulk.row(:shipment, @bulk_seed, id + 1_000).id
    ]

    ObanJob.job(
      Map.merge(
        %{
          id: id,
          state: state,
          worker: role,
          queue: Atom.to_string(@queue),
          now: now,
          max_attempts: max_attempts,
          args: %{
            "operation" => operation,
            "schema" => Atom.to_string(Shipment),
            "backend" => Atom.to_string(Scrypath.Meilisearch),
            "index" => index,
            "sync_mode" => "oban",
            "document_ids" => document_ids,
            "document_count" => length(document_ids)
          }
        },
        Map.new(opts)
      )
    )
  end
end
