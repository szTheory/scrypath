defmodule Scrypath.Reindex do
  @moduledoc false

  require Logger

  alias Scrypath.Meilisearch.IndexManagement
  alias Scrypath.Meilisearch.Settings
  alias Scrypath.Meilisearch.TaskPayload
  alias Scrypath.Meilisearch.Tasks
  alias Scrypath.Operations
  alias Scrypath.Options
  alias Scrypath.Operations.Result
  alias Scrypath.Operations.Task, as: OperationTask
  alias Scrypath.Schema.Metadata

  @meilisearch_default_ranking_rules [:words, :typo, :proximity, :attribute, :sort, :exactness]

  @spec run(module(), keyword()) :: {:ok, map()} | {:error, term()}
  def run(schema_module, opts \\ []) do
    :ok = enforce_ranking_rules_strict!(schema_module)

    meilisearch = Keyword.get(opts, :meilisearch, Scrypath.Meilisearch)
    backfill = Keyword.get(opts, :backfill, Scrypath.Backfill)

    {test_client_extras, rest} = Keyword.split(opts, [:__get_settings_response__])
    dropped = Keyword.drop(rest, [:meilisearch, :backfill])
    config = dropped |> Options.validate_reindex_options!() |> Keyword.merge(test_client_extras)

    backend = Keyword.fetch!(config, :backend)
    live_index = backend.index_name(schema_module, config)
    target_index = Keyword.get(config, :target_index) || "#{live_index}__reindex"

    workflow_config =
      config
      |> Keyword.put(:target_index, target_index)
      |> Keyword.put(:_scrypath_schema, schema_module)

    # The target index is keyed by the document id field the documents carry,
    # not the first Ecto key column (composite keys would collapse rows).
    document_id = Metadata.document_id(schema_module)

    # Read before this run creates anything: what may be deleted is judged against the live
    # index as it was.
    live_before = read_index(meilisearch, live_index, workflow_config)

    with :ok <-
           create_missing_live(
             live_before,
             meilisearch,
             schema_module,
             document_id,
             workflow_config
           ),
         :ok <-
           remove_older_leftover(
             live_before,
             live_index,
             meilisearch,
             schema_module,
             document_id,
             workflow_config
           ),
         {:ok, create_result} <-
           meilisearch.create_index(schema_module, document_id, workflow_config),
         {:ok, _create_result} <- maybe_wait_for_result_task(create_result, workflow_config),
         {:ok, settings_result} <-
           meilisearch.apply_settings(schema_module, target_index, workflow_config),
         {:ok, _settings_result} <- maybe_wait_for_result_task(settings_result, workflow_config),
         :ok <- maybe_verify_settings(schema_module, target_index, workflow_config),
         {:ok, backfill_result} <-
           backfill.run(
             schema_module,
             workflow_config
             |> backfill_config()
             |> Keyword.put(:index_name, target_index)
             # The target was just created, so nothing omitted is in it to delete.
             |> Keyword.put(:_scrypath_fresh_target, true)
           ),
         {:ok, _backfill_result} <-
           maybe_wait_for_backfill_tasks(backfill_result, workflow_config),
         {:ok, cutover} <- maybe_cutover(schema_module, workflow_config, meilisearch) do
      {:ok,
       %{
         live_index: live_index,
         target_index: target_index,
         settings_applied: true,
         batches: Map.fetch!(backfill_result, :batches),
         documents: Map.fetch!(backfill_result, :documents),
         omitted: Map.get(backfill_result, :omitted, 0),
         cutover: cutover
       }}
    end
  end

  defp enforce_ranking_rules_strict!(schema_module) do
    declared = Scrypath.Schema.Metadata.settings(schema_module)

    case Map.get(declared, :ranking_rules) do
      nil ->
        :ok

      rules when is_list(rules) ->
        if ranking_rules_strict?(declared) do
          assert_ranking_rules_cover_defaults!(rules)
        end

        :ok
    end
  end

  defp ranking_rules_strict?(declared) do
    unrec = Map.get(declared, :__unrecognized__, %{})

    cond do
      Map.get(declared, :ranking_rules_strict?) == false -> false
      Map.get(unrec, :ranking_rules_strict?) == false -> false
      Map.get(unrec, "ranking_rules_strict?") == false -> false
      true -> true
    end
  end

  defp assert_ranking_rules_cover_defaults!(rules) do
    normalized = normalized_ranking_rule_tokens(rules)
    missing = @meilisearch_default_ranking_rules -- normalized

    if missing != [] do
      raise ArgumentError,
            "[scrypath] ranking_rules is missing Meilisearch defaults: " <>
              "#{inspect(missing)}. " <>
              "Declared: #{inspect(rules)}. " <>
              "Add the missing defaults OR set settings: %{..., ranking_rules_strict?: false} on the schema to opt out."
    end
  end

  defp normalized_ranking_rule_tokens(rules) do
    Enum.flat_map(rules, fn
      r when is_atom(r) ->
        [r]

      r when is_binary(r) ->
        head = r |> String.split(":") |> List.first()

        try do
          [String.to_existing_atom(head)]
        rescue
          ArgumentError -> []
        end

      _ ->
        []
    end)
  end

  defp maybe_verify_settings(schema_module, target_index, config) do
    if Keyword.get(config, :skip_settings_verification?, false) do
      Logger.warning(
        "[scrypath] skip_settings_verification? is true; skipping post-apply drift check for #{inspect(schema_module)} (target_index=#{target_index}). Drift may go undetected until next reindex without this opt."
      )

      :telemetry.execute(
        [:scrypath, :reindex, :verify_skipped],
        %{},
        %{schema: schema_module, target_index: target_index, reason: :user_opt_out}
      )

      :ok
    else
      Scrypath.Telemetry.span(
        [:scrypath, :reindex, :settings_verified],
        %{schema: schema_module, target_index: target_index},
        fn ->
          result = Settings.verify_applied(schema_module, target_index, config)
          {result, %{result: verify_result_tag(result)}}
        end
      )
    end
  end

  defp verify_result_tag(:ok), do: :parity
  defp verify_result_tag({:error, {:settings_drift, _}}), do: :drift
  defp verify_result_tag({:error, :index_not_found}), do: :index_not_found
  defp verify_result_tag({:error, _}), do: :other_error

  # What the server holds under `name` right now.
  defp read_index(meilisearch, name, config) do
    case meilisearch.get_index(name, config) do
      {:ok, index} -> {:ok, index}
      {:error, {:http_error, 404, _body}} -> :absent
      {:error, _reason} -> :unreadable
    end
  end

  # A first rebuild has no live index, and the cutover swap needs one. It is created empty
  # before the target, so the target is the newer of the two. When another writer creates it
  # first, it is there, which is all this step needs. `apply_settings/2` keeps that failed
  # create as an error.
  defp create_missing_live(:absent, meilisearch, schema_module, document_id, config) do
    if Keyword.get(config, :cutover?) do
      with {:ok, live} <- meilisearch.ensure_live_index(schema_module, document_id, config) do
        await_live(live, config)
      end
    else
      :ok
    end
  end

  defp create_missing_live(_live, _meilisearch, _schema_module, _document_id, _config), do: :ok

  defp await_live(:present, _config), do: :ok

  defp await_live(created, config) do
    case maybe_wait_for_result_task(created, config) do
      {:ok, _created} ->
        :ok

      {:error, {:task_failed, task}} = error ->
        if error_code(task) == "index_already_exists", do: :ok, else: error

      {:error, _reason} = error ->
        error
    end
  end

  # A rebuild leaves the index it replaced under the target name, and the next one has to
  # remove it. Only the default target name is ever removed, only when the live index existed
  # before this run, and only when the leftover is not newer than it. Anything else stays for
  # the create below to refuse, which is also what keeps two rebuilds apart.
  defp remove_older_leftover(
         {:ok, live},
         live_index,
         meilisearch,
         schema_module,
         document_id,
         config
       ) do
    target = Keyword.fetch!(config, :target_index)

    with true <- target == "#{live_index}__reindex",
         {:ok, leftover} <- read_index(meilisearch, target, config),
         {:ok, true} <- IndexManagement.not_newer?(leftover, live) do
      delete_through_claim(leftover, meilisearch, schema_module, document_id, config)
    else
      _keep -> :ok
    end
  end

  defp remove_older_leftover(
         _live,
         _live_index,
         _meilisearch,
         _schema_module,
         _document_id,
         _config
       ),
       do: :ok

  # Two rebuilds may both have read the same leftover, and a delete takes no condition. So the
  # delete goes through a claim: an empty index named after the leftover and its creation time,
  # which only one caller can create. The holder reads the target again and deletes it only if
  # it is still that leftover.
  defp delete_through_claim(leftover, meilisearch, schema_module, document_id, config) do
    target = Keyword.fetch!(config, :target_index)
    %{"createdAt" => created_at} = leftover
    {:ok, time} = IndexManagement.timestamp(created_at)
    claim = "#{target}__claim_#{DateTime.to_unix(time, :microsecond)}"

    case create_claim(claim, meilisearch, schema_module, document_id, config) do
      :ok ->
        case read_index(meilisearch, target, config) do
          {:ok, %{"createdAt" => ^created_at}} ->
            delete_claimed(target, claim, meilisearch, config)

          _replaced_or_unreadable ->
            release_claim(claim, meilisearch, config)
        end

      :not_claimed ->
        :ok
    end
  end

  defp create_claim(claim, meilisearch, schema_module, document_id, config) do
    config = Keyword.put(config, :target_index, claim)

    with {:ok, result} <- meilisearch.create_index(schema_module, document_id, config),
         {:ok, _result} <- maybe_wait_for_result_task(result, config) do
      :ok
    else
      {:error, _reason} -> :not_claimed
    end
  end

  defp delete_claimed(target, claim, meilisearch, config) do
    case delete_and_wait(target, meilisearch, config) do
      :ok ->
        release_claim(claim, meilisearch, config)

      # The delete task finished, so no delete is left to run.
      {:error, {finished, task}} = error when finished in [:task_failed, :cancelled] ->
        :ok = release_claim(claim, meilisearch, config)
        if error_code(task) == "index_not_found", do: :ok, else: error

      # Nothing says whether the delete will still run. The claim stays, so that no later run
      # deletes this leftover behind a new build.
      {:error, _reason} = error ->
        error
    end
  end

  # Releasing only removes an empty index, so a failure here never fails the run.
  defp release_claim(claim, meilisearch, config) do
    case delete_and_wait(claim, meilisearch, config) do
      :ok ->
        :ok

      {:error, reason} ->
        Logger.warning(
          "[scrypath] could not delete the claim index #{claim} (#{error_kind(reason)}). " <>
            "It is empty and can be deleted by hand."
        )
    end
  end

  defp delete_and_wait(name, meilisearch, config) do
    with {:ok, response} <- meilisearch.delete_index(name, config),
         {:ok, task} <- TaskPayload.normalize(response),
         {:ok, _task} <- Tasks.wait_for_task(task, config) do
      :ok
    end
  end

  defp error_code(%{raw: %{"error" => %{"code" => code}}}), do: code
  defp error_code(_task), do: nil

  # The tag of an error reason, so a log line never carries a response body.
  defp error_kind(reason) when is_tuple(reason), do: elem(reason, 0)
  defp error_kind(reason), do: reason

  defp maybe_cutover(schema_module, config, meilisearch) do
    if Keyword.get(config, :cutover?) do
      case meilisearch.swap_indexes(schema_module, config) do
        {:ok, result} ->
          case maybe_wait_for_result_task(result, config) do
            {:ok, _waited} -> {:ok, true}
            {:error, reason} -> {:error, reason}
          end

        {:error, reason} ->
          {:error, reason}
      end
    else
      {:ok, false}
    end
  end

  defp maybe_wait_for_result_task(result, config) do
    case followable_task(result) do
      %OperationTask{source: :meilisearch} = task ->
        wait_for_result_task(result, task, config)

      %OperationTask{} ->
        {:ok, result}

      nil ->
        {:ok, result}
    end
  end

  defp wait_for_result_task(result, task, config) do
    case Tasks.wait_for_task(task, config) do
      {:ok, waited_task} -> {:ok, put_followable_task(result, waited_task)}
      {:error, reason} -> {:error, reason}
    end
  end

  defp maybe_wait_for_backfill_tasks(%{batch_results: batch_results} = result, config)
       when is_list(batch_results) do
    batch_results
    |> Enum.reduce_while({:ok, []}, fn batch_result, {:ok, acc} ->
      case maybe_wait_for_batch_tasks(batch_result, config) do
        {:ok, waited_batch_result} -> {:cont, {:ok, [waited_batch_result | acc]}}
        {:error, reason} -> {:halt, {:error, reason}}
      end
    end)
    |> case do
      {:ok, waited_batch_results} ->
        {:ok, %{result | batch_results: Enum.reverse(waited_batch_results)}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp maybe_wait_for_backfill_tasks(result, _config), do: {:ok, result}

  # A backfill page is written in several chunks (D-02), each with its own task.
  # Every chunk task must succeed before cutover, so waiting only on the last one
  # could swap in an index missing an earlier chunk's documents. Delete chunk tasks
  # are waited on too. A reindex target is fresh, so backfill submits no deletes
  # today, but cutover must never depend on that.
  defp maybe_wait_for_batch_tasks(batch_result, config)
       when is_map(batch_result) and not is_struct(batch_result) do
    tasks = Map.get(batch_result, :tasks, [])
    delete_tasks = Map.get(batch_result, :delete_tasks, [])

    if tasks == [] and delete_tasks == [] do
      maybe_wait_for_result_task(batch_result, config)
    else
      with {:ok, waited_tasks} <- wait_for_each_task(tasks, config),
           {:ok, waited_delete_tasks} <- wait_for_each_task(delete_tasks, config) do
        {:ok,
         batch_result
         |> put_waited(:task, :tasks, waited_tasks)
         |> put_waited(:delete_task, :delete_tasks, waited_delete_tasks)}
      end
    end
  end

  defp maybe_wait_for_batch_tasks(batch_result, config),
    do: maybe_wait_for_result_task(batch_result, config)

  defp wait_for_each_task(tasks, config) do
    tasks
    |> Enum.reduce_while({:ok, []}, fn task, {:ok, acc} ->
      case maybe_wait_for_result_task(%{task: task}, config) do
        {:ok, %{task: waited_task}} -> {:cont, {:ok, [waited_task | acc]}}
        {:error, reason} -> {:halt, {:error, reason}}
      end
    end)
    |> case do
      {:ok, waited_tasks} -> {:ok, Enum.reverse(waited_tasks)}
      {:error, reason} -> {:error, reason}
    end
  end

  defp put_waited(batch_result, _last_key, _list_key, []), do: batch_result

  defp put_waited(batch_result, last_key, list_key, waited_tasks) do
    batch_result
    |> Map.put(last_key, List.last(waited_tasks))
    |> Map.put(list_key, waited_tasks)
  end

  defp followable_task(%Result{task: %OperationTask{} = task}), do: task
  defp followable_task(%{task: %OperationTask{} = task}), do: task

  defp followable_task(%{task: task}) when is_map(task),
    do: Operations.task_from_backend(task, source: :meilisearch)

  defp followable_task(_result), do: nil

  defp put_followable_task(%Result{} = result, task), do: %{result | task: task}
  defp put_followable_task(result, task) when is_map(result), do: %{result | task: task}

  # Reindex workflow config carries keys that only apply to managed reindex
  # (settings, verify skips, internal schema pointer). Backfill validates a
  # smaller option surface — pass only what `Options.validate_backfill_options!/1` allows.
  @backfill_pass_through_keys [
    :backend,
    :repo,
    :batch_size,
    :query,
    :index_prefix,
    :index_name,
    :meilisearch_url,
    :meilisearch_api_key,
    :meilisearch_client,
    :req_options,
    :inline_poll_interval,
    :inline_timeout,
    :sync_mode
  ]

  defp backfill_config(config) do
    Keyword.take(config, @backfill_pass_through_keys)
  end
end
