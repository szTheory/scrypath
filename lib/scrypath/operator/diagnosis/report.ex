defmodule Scrypath.Operator.Diagnosis.Report do
  @moduledoc false

  alias Scrypath.Operator.Diagnosis
  alias Scrypath.Operator.FailedWork.Translation

  @limit 32_768
  @categories [:failed, :retrying, :pending]
  @checks %{
    inspect_failed: "Inspect failed work in the relevant source to understand the failure.",
    inspect_retrying: "Inspect retrying queue work to understand why attempts continue.",
    inspect_pending: "Inspect pending work to determine whether it is progressing.",
    inspect_backend: "Inspect backend task access and history to resolve missing evidence.",
    inspect_queue: "Inspect queue access and history to resolve missing evidence."
  }
  @error ~s({"format":"0.1","outcome":"error","error":"report_unavailable"})

  @doc false
  def valid_invocation?(schema, opts) do
    Keyword.keyword?(opts) and Keyword.get(opts, :format, "0.1") == "0.1" and
      match?({:ok, _}, schema_name(schema)) and
      match?({:ok, _}, timestamp(Keyword.get(opts, :observed_at, DateTime.utc_now())))
  rescue
    _ -> false
  catch
    _, _ -> false
  end

  def encode(result, opts \\ []) do
    with {:ok, evidence} <- result,
         true <- valid_invocation?(evidence.schema, opts),
         {:ok, schema} <- schema_name(evidence.schema),
         true <- evidence.mode in [:inline, :manual, :oban],
         {:ok, timestamp} <- timestamp(Keyword.get(opts, :observed_at, DateTime.utc_now())),
         true <- evidence.backend.state in [:observed, :error],
         true <- valid_queue_mode?(evidence.mode, evidence.queue.state),
         true <- evidence.queue.state != :observed or is_list(evidence.queue.summary[:retrying]),
         true <- valid_source?(evidence.backend),
         true <- valid_source?(evidence.queue) do
      {outcome, priority} = Diagnosis.verdict(evidence)
      {backend, backend_refs} = project_source(evidence.backend, :backend)
      {queue, queue_refs} = project_source(evidence.queue, :queue)

      document = %{
        format: "0.1",
        scrypath_version: version(),
        schema: schema,
        mode: evidence.mode,
        observed_at: timestamp,
        environment: environment(Keyword.get(opts, :environment)),
        outcome: outcome,
        priority: priority,
        sources: %{backend: backend, queue: queue},
        references: backend_refs ++ queue_refs,
        checks: checks(evidence)
      }

      case Jason.encode(document) do
        {:ok, json} -> bounded(outcome, json)
        _ -> {:error, @error}
      end
    else
      _ -> {:error, @error}
    end
  rescue
    _ -> {:error, @error}
  catch
    _, _ -> {:error, @error}
  end

  @doc false
  def bounded(outcome, json) when is_binary(json) do
    if byte_size(json) <= @limit, do: {outcome, json}, else: {:error, @error}
  end

  defp schema_name(schema) when is_atom(schema) and not is_nil(schema) do
    name = inspect(schema)

    if Code.ensure_loaded?(schema) and function_exported?(schema, :__scrypath__, 1) and
         byte_size(name) <= 255 and
         Regex.match?(~r/\A[A-Z][A-Za-z0-9_]*(\.[A-Z][A-Za-z0-9_]*)*\z/, name),
       do: {:ok, name},
       else: :error
  end

  defp schema_name(_), do: :error

  defp timestamp(%DateTime{} = dt),
    do: {:ok, dt |> DateTime.shift_zone!("Etc/UTC") |> DateTime.to_iso8601()}

  defp timestamp(_), do: :error
  defp environment(value) when value in [:dev, :test, :prod, :staging, :preview], do: value
  defp environment(value) when value in ["dev", "test", "prod", "staging", "preview"], do: value
  defp environment(_), do: :unknown

  defp version do
    case Application.spec(:scrypath, :vsn) do
      value when is_list(value) ->
        text = List.to_string(value)

        if byte_size(text) <= 64 and Regex.match?(~r/\A[0-9A-Za-z.+-]+\z/, text),
          do: text,
          else: "unknown"

      _ ->
        "unknown"
    end
  end

  defp valid_queue_mode?(:oban, state), do: state in [:observed, :unread, :error]
  defp valid_queue_mode?(_, state), do: state == :unused

  defp valid_source?(
         %{state: state, visibility: visibility, cuts: cuts, success_cuts: success} = source
       ) do
    state in [:observed, :unused, :unread, :error] and visibility in [:verified, :unverified] and
      is_list(cuts) and Enum.all?(cuts, &(&1 in @categories)) and is_list(success) and
      Enum.all?(success, &(&1 in [:succeeded, :older_completed])) and valid_source_state?(source)
  end

  defp valid_source?(_), do: false

  defp valid_source_state?(%{
         state: :observed,
         summary: %{failed: failed, pending: pending} = summary,
         inputs: inputs
       })
       when is_list(failed) and is_list(pending) and is_list(inputs),
       do: is_list(Map.get(summary, :retrying, []))

  defp valid_source_state?(%{state: :unused, reason: :sync_mode}), do: true

  defp valid_source_state?(%{state: :unread, reason: reason}),
    do: reason in [:oban_not_available, :no_running_instance, :unsupported_engine]

  defp valid_source_state?(%{state: :error, reason: _}), do: true
  defp valid_source_state?(_), do: false

  defp project_source(%{state: :observed} = source, name) do
    items =
      Enum.flat_map(@categories, fn category ->
        Enum.map(Map.get(source.summary, category, []), &{category, &1})
      end)

    counts =
      Map.new(@categories, fn category ->
        {category,
         %{
           value: Enum.count(items, fn {c, _} -> c == category end),
           lower_bound: category in source.cuts
         }}
      end)

    inputs = index_inputs(name, source.inputs)

    classified =
      Enum.map(items, fn {category, item} ->
        {id(item.id), category, reason(name, Map.get(inputs, lookup_key(item.id)))}
      end)

    reasons = classified |> Enum.map(&elem(&1, 2)) |> Enum.frequencies()
    refs = classified |> Enum.filter(&(elem(&1, 0) != nil)) |> Enum.uniq_by(&elem(&1, 0))
    sorted = Enum.sort_by(refs, fn {identifier, _, _} -> String.to_integer(identifier) end, :desc)
    selected = Enum.take(sorted, 20)

    references =
      Enum.map(selected, fn {identifier, state, reason} ->
        %{source: name, id: identifier, state: state, reason: reason}
      end)

    {%{
       state: source.state,
       unavailable_reason: nil,
       visibility: source.visibility,
       cuts: source.cuts,
       success_cuts: source.success_cuts,
       counts: counts,
       reason_counts: reasons,
       details_omitted: length(selected) < length(classified)
     }, references}
  end

  defp project_source(source, _) do
    {%{
       state: source.state,
       unavailable_reason: unavailable_reason(source),
       visibility: source.visibility,
       cuts: source.cuts,
       success_cuts: source.success_cuts,
       counts: nil,
       reason_counts: nil,
       details_omitted: false
     }, []}
  end

  defp id(n) when is_integer(n) and n >= 0 and n < 100_000_000_000_000_000_000,
    do: Integer.to_string(n)

  defp id(s) when is_binary(s) and byte_size(s) in 1..20 do
    if Regex.match?(~r/\A[0-9]+\z/, s),
      do: s |> String.to_integer() |> Integer.to_string(),
      else: nil
  end

  defp id(_), do: nil

  defp index_inputs(name, inputs) when is_list(inputs) do
    Enum.reduce(inputs, %{}, fn input, acc ->
      Map.put_new(acc, lookup_key(input_id(name, input)), input)
    end)
  end

  defp index_inputs(_, _), do: %{}

  defp lookup_key(value),
    do: if(canonical = id(value), do: {:id, canonical}, else: {:invalid, value})

  defp reason(name, input) do
    case {name, input} do
      {:backend, %{raw: raw}} -> Translation.classify_backend_error(raw)
      {:queue, %{} = job} -> Translation.classify_queue_job(job)
      _ -> :unknown
    end
  end

  defp input_id(:backend, %{id: id}), do: id
  defp input_id(:queue, input) when is_map(input), do: Map.get(input, :id) || Map.get(input, "id")
  defp input_id(_, _), do: nil

  defp unavailable_reason(%{state: :error}), do: :read_failed
  defp unavailable_reason(%{state: :unused, reason: :sync_mode}), do: :sync_mode

  defp unavailable_reason(%{state: :unread, reason: reason})
       when reason in [:oban_not_available, :no_running_instance, :unsupported_engine], do: reason

  defp unavailable_reason(_), do: :unknown

  defp checks(evidence) do
    work =
      for category <- @categories,
          Enum.any?([evidence.backend, evidence.queue], fn s ->
            s.state == :observed and Map.get(s.summary, category, []) != []
          end),
          do:
            Map.fetch!(
              %{failed: :inspect_failed, retrying: :inspect_retrying, pending: :inspect_pending},
              category
            )

    gaps =
      for {name, source} <- [backend: evidence.backend, queue: evidence.queue],
          source.state not in [:unused, :observed] or
            (source.state == :observed and (source.visibility != :verified or source.cuts != [])),
          do: if(name == :backend, do: :inspect_backend, else: :inspect_queue)

    Enum.map(work ++ gaps, &%{code: &1, explanation: Map.fetch!(@checks, &1)})
  end
end
