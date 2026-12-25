defmodule Scrypath.Operator.DiagnosisTest do
  use ExUnit.Case, async: true

  alias Scrypath.Operator.Diagnosis

  defmodule Client do
    def tasks(filters, config) do
      send(self(), {:tasks, filters})

      case Keyword.fetch!(config, :response) do
        :error ->
          {:error, :backend_down}

        fun when is_function(fun, 1) ->
          fun.(filters)

        tasks ->
          statuses = String.split(filters[:statuses], ",")
          {:ok, %{results: Enum.filter(tasks, &(&1["status"] in statuses)), next: nil}}
      end
    end
  end

  defmodule Inspector do
    def list_jobs(_, config) do
      send(self(), :queue_read)

      case Keyword.fetch!(config, :jobs) do
        :error -> {:error, :queue_down}
        jobs -> {:ok, jobs}
      end
    end
  end

  defp config(response, jobs, mode \\ :oban) do
    [
      backend: Scrypath.Meilisearch,
      sync_mode: mode,
      index_prefix: "tenant",
      meilisearch_client: Client,
      response: response,
      oban_inspector: Inspector,
      jobs: jobs
    ]
  end

  defp task(status),
    do: %{
      "uid" => 1,
      "status" => status,
      "type" => "documentDeletion",
      "indexUid" => "tenant_searchable_post"
    }

  test "public diagnosis closes invalid invocations without stopping the caller" do
    fixed = ~s({"format":"0.1","outcome":"error","error":"report_unavailable"})

    for opts <- [
          :bad,
          [not_a_keyword: true, invalid: :sentinel],
          [format: "9.9"],
          [backend: :invalid]
        ] do
      assert {:error, ^fixed} = Scrypath.diagnose(SearchablePost, opts)
    end

    assert {:error, ^fixed} = Scrypath.diagnose(nil, backend: Scrypath.Meilisearch)
    assert Process.alive?(self())
  end

  test "invalid report metadata is rejected before reading either source" do
    fixed = ~s({"format":"0.1","outcome":"error","error":"report_unavailable"})
    opts = [backend: Scrypath.Meilisearch, meilisearch_client: Client, oban_inspector: Inspector]

    for invalid <- [[observed_at: :invalid], [format: "unsupported"]] do
      assert {:error, ^fixed} = Scrypath.diagnose(SearchablePost, invalid ++ opts)
      refute_received {:tasks, _}
      refute_received :queue_read
    end

    assert {:error, ^fixed} = Scrypath.diagnose(nil, opts)
    refute_received {:tasks, _}
    refute_received :queue_read
  end

  test "legacy readers return the first error and skip the queue on a backend failure" do
    for reader <- [Scrypath.Operator.Status, Scrypath.Operator.FailedWork] do
      assert {:error, :backend_down} = reader.fetch(SearchablePost, config(:error, :error), [])
      assert_received {:tasks, _}
      refute_received :queue_read
      assert {:error, :queue_down} = reader.fetch(SearchablePost, config([], :error), [])
      assert_received :queue_read
    end
  end

  test "each source survives a sibling error" do
    assert {:ok, evidence} =
             Diagnosis.collect(SearchablePost, config([task("failed")], :error), [])

    assert {:problem, :failed} = Diagnosis.verdict(evidence)
    assert evidence.backend.state == :observed
    assert evidence.queue.state == :error
    assert_received :queue_read

    assert {:ok, evidence} =
             Diagnosis.collect(SearchablePost, config(:error, [%{id: 2, state: "retryable"}]), [])

    assert {:problem, :retrying} = Diagnosis.verdict(evidence)
    assert evidence.backend.state == :error
    assert evidence.queue.state == :observed
  end

  test "empty task history cannot prove visibility and invalid mode reads nothing" do
    assert {:ok, evidence} = Diagnosis.collect(SearchablePost, config([], [], :manual), [])
    assert {:incomplete, nil} = Diagnosis.verdict(evidence)
    assert evidence.queue.state == :unused
    assert {:error, _} = Diagnosis.collect(SearchablePost, config([], [], :invalid), [])
  end

  test "malformed, foreign, and non-progressing pages cannot prove visibility" do
    for page <- [
          %{results: [%{"status" => "succeeded", "indexUid" => "tenant_searchable_post"}]},
          %{results: [Map.put(task("succeeded"), "status", "unknown")]},
          %{results: [Map.put(task("succeeded"), "indexUid", "foreign")]},
          %{results: [Map.delete(task("succeeded"), "indexUid")]},
          %{results: "not a list"},
          %{results: [task("succeeded")], total: -1},
          %{results: [], next: 1}
        ] do
      assert {:ok, evidence} =
               Diagnosis.collect(SearchablePost, config(fn _ -> {:ok, page} end, [], :manual), [])

      refute Diagnosis.verdict(evidence) == {:clear, nil}
    end
  end

  test "success-only cuts remain visible and do not block clear" do
    response = fn filters ->
      if filters[:statuses] == "succeeded",
        do: {:ok, %{results: [task("succeeded")], next: 1}},
        else: {:ok, %{results: []}}
    end

    assert {:ok, evidence} =
             Diagnosis.collect(SearchablePost, config(response, [], :manual),
               task_history_limit: 1
             )

    assert {:clear, nil} = Diagnosis.verdict(evidence)
    assert evidence.backend.success_cuts == [:succeeded]
  end

  test "a cut without any witness remains incomplete" do
    response = fn filters ->
      if filters[:statuses] == "succeeded",
        do: {:ok, %{results: [task("failed")], next: 1}},
        else: {:ok, %{results: []}}
    end

    assert {:ok, evidence} =
             Diagnosis.collect(SearchablePost, config(response, [], :manual),
               task_history_limit: 1
             )

    assert {:incomplete, nil} = Diagnosis.verdict(evidence)
  end

  test "priority, cancellations, queue modes and empty observations remain distinct" do
    assert {:ok, failed} =
             Diagnosis.collect(
               SearchablePost,
               config([task("canceled")], [%{id: 8, state: "retryable"}]),
               []
             )

    assert {:problem, :failed} = Diagnosis.verdict(failed)
    assert [%{state: :failed}] = failed.backend.summary.failed
    assert {:ok, pending} = Diagnosis.collect(SearchablePost, config([task("enqueued")], []), [])
    assert {:problem, :pending} = Diagnosis.verdict(pending)
    assert pending.queue.state == :observed

    for mode <- [:manual, :inline] do
      assert {:ok, evidence} =
               Diagnosis.collect(SearchablePost, config([task("succeeded")], [], mode), [])

      assert {:clear, nil} = Diagnosis.verdict(evidence)
      assert evidence.queue.state == :unused
    end

    assert {:ok, errors} = Diagnosis.collect(SearchablePost, config(:error, :error), [])
    assert {:incomplete, nil} = Diagnosis.verdict(errors)
    assert errors.backend.state == :error and errors.queue.state == :error
  end

  test "invalid configuration does not read either source" do
    bad = Keyword.put(config([task("succeeded")], []), :meilisearch_url, 42)
    assert {:error, :invalid_invocation} = Diagnosis.collect(SearchablePost, bad, [])
    refute_received {:tasks, _}
    refute_received :queue_read
  end

  test "a cut pending window remains incomplete after a later success supersedes it" do
    response = fn filters ->
      case filters[:statuses] do
        "enqueued,processing" -> {:ok, %{results: [task("enqueued")], next: 1}}
        "succeeded" -> {:ok, %{results: [task("succeeded")]}}
        _ -> {:ok, %{results: []}}
      end
    end

    assert {:ok, evidence} =
             Diagnosis.collect(SearchablePost, config(response, [], :manual),
               task_history_limit: 1
             )

    assert evidence.backend.summary.pending == []
    assert evidence.backend.cuts == [:pending]
    assert {:incomplete, nil} = Diagnosis.verdict(evidence)
  end

  test "contradictory pages never turn a successful task into a clear verdict" do
    for failed_page <- [
          %{results: [task("succeeded")], total: 2},
          %{results: [task("succeeded")]},
          %{results: [task("failed")]},
          %{results: [task("failed")], total: 2},
          %{results: [task("failed")], next: 1}
        ] do
      response = fn filters ->
        case {filters[:statuses], filters[:from]} do
          {"failed", nil} -> {:ok, failed_page}
          {"succeeded", nil} -> {:ok, %{results: [task("succeeded")]}}
          _ -> {:ok, %{results: []}}
        end
      end

      assert {:ok, evidence} =
               Diagnosis.collect(SearchablePost, config(response, [], :manual), [])

      refute Diagnosis.verdict(evidence) == {:clear, nil}
    end
  end

  test "a repeated cursor fails within the bounded read" do
    response = fn _ -> {:ok, %{results: [task("enqueued")], next: 1}} end

    assert {:ok, evidence} =
             Diagnosis.collect(SearchablePost, config(response, [], :manual),
               task_history_limit: 10
             )

    assert evidence.backend.state == :error
    assert {:incomplete, nil} = Diagnosis.verdict(evidence)
    assert_received {:tasks, _}
    assert_received {:tasks, _}
    refute_received {:tasks, _}
  end

  test "an unavailable Oban instance is unread rather than empty" do
    opts =
      config([task("succeeded")], [])
      |> Keyword.delete(:oban_inspector)
      |> Keyword.put(:oban, NoSuchOban)

    assert {:ok, evidence} = Diagnosis.collect(SearchablePost, opts, [])
    assert evidence.queue.state == :unread
    assert evidence.queue.reason == :no_running_instance
    assert {:incomplete, nil} = Diagnosis.verdict(evidence)
  end
end
