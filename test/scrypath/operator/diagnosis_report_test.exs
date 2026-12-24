defmodule Scrypath.Operator.DiagnosisReportTest do
  use ExUnit.Case, async: true

  alias Scrypath.Operator.Diagnosis
  alias Scrypath.Operator.Diagnosis.Report

  defmodule Client do
    def tasks([_, _, {:statuses, "failed"} | _], _),
      do:
        {:ok,
         %{
           results: [
             %{
               "uid" => 9,
               "status" => "failed",
               "type" => "documentDeletion",
               "indexUid" => "scrypath_searchable_post",
               "error" => %{"type" => "invalid_request", "message" => "secret"}
             }
           ]
         }}

    def tasks(_, _), do: {:ok, %{results: []}}
  end

  defmodule Inspector do
    def list_jobs(_, _), do: {:error, "secret"}
  end

  test "preserves known work alongside an unavailable queue without private text" do
    config = [
      backend: Scrypath.Meilisearch,
      sync_mode: :oban,
      meilisearch_client: Client,
      oban_inspector: Inspector
    ]

    assert {:ok, evidence} = Diagnosis.collect(SearchablePost, config, [])

    assert {:problem, json} =
             Report.encode({:ok, evidence}, observed_at: ~U[2026-01-01 00:00:00Z])

    report = Jason.decode!(json)
    assert report["format"] == "0.1"
    assert report["sources"]["backend"]["state"] == "observed"
    assert report["sources"]["queue"]["state"] == "error"

    assert [%{"source" => "backend", "id" => "9", "state" => "failed", "reason" => "validation"}] =
             report["references"]

    assert Enum.map(report["checks"], & &1["code"]) == ["inspect_failed", "inspect_queue"]
    refute json =~ "secret"
  end

  defp source(items, inputs \\ []) do
    %{
      state: :observed,
      visibility: :verified,
      cuts: [],
      success_cuts: [],
      summary: %{failed: items, retrying: [], pending: []},
      inputs: inputs
    }
  end

  defp item(id), do: %{id: id}

  defp evidence(backend, queue),
    do: %{schema: SearchablePost, mode: :oban, backend: backend, queue: queue}

  defp report(evidence),
    do:
      evidence
      |> then(&Report.encode({:ok, &1}, observed_at: ~U[2026-01-01 00:00:00Z]))
      |> elem(1)
      |> Jason.decode!()

  test "references are numeric, source qualified, deduplicated and independently bounded" do
    bad = ["-1", " 1", "1x", "123456789012345678901", "１２", "secret"]
    backend = source(Enum.map(Enum.to_list(1..21) ++ ["009", 9] ++ bad, &item/1))
    queue = source([item(9), item(10)])
    decoded = report(evidence(backend, queue))
    refs = decoded["references"]
    assert length(refs) == 22
    assert Enum.take(Enum.map(refs, & &1["id"]), 3) == ["21", "20", "19"]

    assert Enum.take(refs, -2) == [
             %{"id" => "10", "state" => "failed", "reason" => "unknown", "source" => "queue"},
             %{"id" => "9", "state" => "failed", "reason" => "unknown", "source" => "queue"}
           ]

    assert decoded["sources"]["backend"]["counts"]["failed"] == %{
             "value" => 29,
             "lower_bound" => false
           }

    assert decoded["sources"]["backend"]["details_omitted"]
    refute decoded["sources"]["queue"]["details_omitted"]
  end

  test "all closed reason classes survive with invalid identifiers" do
    jobs = [
      %{id: "bad", state: "discarded", errors: ["timeout"]},
      %{id: 2, state: "discarded", errors: ["Ecto.CastError"]},
      %{id: 3, state: "discarded", errors: ["invalid_state"]},
      %{id: 4, state: "discarded", errors: []},
      %{id: 5, state: "cancelled", errors: []}
    ]

    decoded = report(evidence(source([]), source(Enum.map(jobs, &item(&1.id)), jobs)))

    assert decoded["sources"]["queue"]["reason_counts"] == %{
             "transport" => 1,
             "validation" => 1,
             "backend_rejected" => 1,
             "queue_exhausted" => 1,
             "unknown" => 1
           }
  end

  test "hostile values never reach the report through raw inputs or invocation errors" do
    secrets = [
      "user:private@host",
      "api_key_marker",
      "record_marker",
      "raw_error_marker",
      "environment_marker"
    ]

    [uri, key, payload, error, env] = secrets

    backend =
      source([item(1)], [
        %{id: 1, raw: %{"url" => "https://" <> uri, "api_key" => key, "error" => error}}
      ])

    queue = source([item(2)], [%{id: 2, args: %{document: payload}, errors: [error]}])
    e = evidence(backend, queue)

    for result <- [
          {:ok, e},
          {:error, %{message: error, url: uri, api_key: key}},
          {:ok, Map.put(e, :index, payload)}
        ] do
      {_, json} = Report.encode(result, environment: env, api_key: key)
      assert is_map(Jason.decode!(json))
      for secret <- secrets, do: refute(json =~ secret)
    end
  end

  test "invalid options and source codes return a fixed safe error" do
    e = evidence(source([]), source([]))

    for {result, opts} <- [
          {{:error, "secret"}, []},
          {{:ok, e}, [format: "9"]},
          {{:ok, put_in(e.backend.state, :secret)}, []},
          {{:ok, e}, [observed_at: "secret"]}
        ] do
      assert {:error, json} = Report.encode(result, opts)

      assert Jason.decode!(json) == %{
               "format" => "0.1",
               "outcome" => "error",
               "error" => "report_unavailable"
             }

      refute json =~ "secret"
    end
  end

  test "byte limit checks encoded JSON including multibyte characters" do
    json = Jason.encode!(%{value: String.duplicate("é", 16_378)})
    assert byte_size(json) == 32_768
    assert {:clear, ^json} = Report.bounded(:clear, json)
    larger = Jason.encode!(%{value: String.duplicate("é", 16_378) <> "a"})
    assert byte_size(larger) == 32_769
    assert {:error, error} = Report.bounded(:clear, larger)
    assert Jason.decode!(error)["error"] == "report_unavailable"
  end

  test "contract has exact fields and rejects unknown source codes and missing data" do
    e = evidence(source([]), source([]))
    decoded = report(e)

    assert Map.keys(decoded) |> Enum.sort() ==
             ~w(checks environment format mode observed_at outcome priority references schema scrypath_version sources)

    assert Map.keys(decoded["sources"]["backend"]) |> Enum.sort() ==
             ~w(counts cuts details_omitted reason_counts state success_cuts unavailable_reason visibility)

    assert decoded["environment"] == "unknown"
    assert decoded["outcome"] == "clear"

    assert {:error, _} =
             Report.encode(
               {:ok, put_in(e.queue, Map.merge(e.queue, %{state: :unread, reason: :alien}))}
             )

    assert {:error, _} = Report.encode({:ok, Map.delete(e, :backend)})

    assert {:error, _} =
             Report.encode({:ok, update_in(e.backend.summary, &Map.delete(&1, :failed))})

    assert {:error, _} =
             Report.encode({:ok, update_in(e.queue.summary, &Map.delete(&1, :retrying))})

    unused = %{e.queue | state: :unused, visibility: :unverified} |> Map.put(:reason, :sync_mode)
    assert {:error, _} = Report.encode({:ok, %{e | queue: unused}})
    assert {:error, _} = Report.encode({:ok, %{e | backend: unused}})
    assert {:error, _} = Report.encode({:ok, %{e | mode: :manual}})
    assert {:error, _} = Report.encode({:ok, put_in(e.backend.cuts, [:alien])})
    assert {:error, _} = Report.encode({:ok, put_in(e.backend.summary.failed, "bad")})
    assert {:clear, json} = Report.encode({:ok, e}, environment: "staging")
    assert Jason.decode!(json)["environment"] == "staging"
  end

  test "sampling twenty references does not change the verdict or evidence completeness" do
    for n <- [20, 21] do
      backend = source(Enum.map(1..n, &item/1))
      decoded = report(evidence(backend, source([])))
      assert decoded["outcome"] == "problem"
      assert decoded["sources"]["backend"]["counts"]["failed"]["value"] == n
      assert decoded["sources"]["backend"]["details_omitted"] == (n == 21)
      assert length(decoded["references"]) == min(n, 20)
    end
  end

  test "outcomes, cuts and unread sources keep distinct meanings" do
    backend = %{source([]) | cuts: [:failed], success_cuts: [:succeeded]}

    queue = %{
      state: :unread,
      reason: :no_running_instance,
      visibility: :unverified,
      cuts: [],
      success_cuts: [],
      summary: nil,
      inputs: nil
    }

    decoded = report(evidence(backend, queue))
    assert decoded["outcome"] == "incomplete"

    assert decoded["sources"]["backend"]["counts"]["failed"] == %{
             "value" => 0,
             "lower_bound" => true
           }

    assert decoded["sources"]["backend"]["success_cuts"] == ["succeeded"]
    assert decoded["sources"]["queue"]["counts"] == nil
    assert decoded["sources"]["queue"]["unavailable_reason"] == "no_running_instance"
    assert Enum.map(decoded["checks"], & &1["code"]) == ["inspect_backend", "inspect_queue"]
    assert {:error, json} = Report.encode({:error, :invalid_invocation})
    assert Jason.decode!(json)["outcome"] == "error"
  end
end
