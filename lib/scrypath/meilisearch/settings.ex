defmodule Scrypath.Meilisearch.Settings do
  @moduledoc false

  alias Scrypath.Meilisearch.Client
  alias Scrypath.Meilisearch.Settings.Wire
  alias Scrypath.Meilisearch.Tasks
  alias Scrypath.Meilisearch.TaskPayload
  alias Scrypath.Options
  alias Scrypath.Operations.Task, as: OpTask
  alias Scrypath.Telemetry

  @hot_apply_allowlist [:synonyms, :stop_words, :typo_tolerance]

  # Meilisearch stores these as sets and answers in its own order.
  @set_valued_keys ~w(sortableAttributes stopWords separatorTokens nonSeparatorTokens dictionary)

  @spec resolve(module(), keyword()) :: map()
  def resolve(schema_module, config) do
    declared =
      schema_module
      |> Scrypath.Schema.Metadata.settings()
      |> maybe_normalize()

    override =
      config
      |> Keyword.get(:settings, %{})
      |> maybe_normalize()

    merged =
      case Keyword.get(config, :settings_merge, :replace) do
        :deep -> deep_merge(declared, override)
        _ -> Map.merge(declared, override)
      end

    schema_module
    |> merge_declared_filterable_attributes(merged)
    |> merge_faceting_filterable_attributes(schema_module)
    |> merge_declared_sortable_attributes(schema_module)
  end

  defp merge_declared_filterable_attributes(schema_module, settings) do
    declared =
      schema_module.__scrypath__(:filterable)
      |> List.wrap()

    if declared == [] do
      settings
    else
      existing = filterable_attributes_list(Map.get(settings, :filterable_attributes))
      covered = filterable_covered_names(existing)

      appended =
        declared
        |> Enum.reject(&(filterable_name(&1) in covered))
        |> Enum.map(&filterable_name/1)

      Map.put(settings, :filterable_attributes, existing ++ appended)
    end
  end

  # Facet-derived `filterableAttributes` entries augment `resolve/2` after declared settings
  # merge. Explicit `settings:` entries for the same attribute win: existing maps are kept
  # unchanged; bare strings for facet attributes are upgraded to granular object form with facet search.
  defp merge_faceting_filterable_attributes(settings, schema_module) do
    faceting = Scrypath.Schema.Metadata.faceting(schema_module)
    attrs = Keyword.get(faceting, :attributes, [])

    if attrs == [] do
      settings
    else
      facet_names = MapSet.new(attrs, &Atom.to_string/1)
      list = filterable_attributes_list(Map.get(settings, :filterable_attributes))

      {converted, covered} =
        Enum.map_reduce(list, MapSet.new(), fn entry, covered ->
          transform_filterable_for_faceting(entry, facet_names, covered)
        end)

      appended =
        attrs
        |> Enum.reject(&MapSet.member?(covered, Atom.to_string(&1)))
        |> Enum.map(&facet_filterable_object/1)

      Map.put(settings, :filterable_attributes, converted ++ appended)
    end
  end

  # Declared `sortable:` names are always sent. Explicit `sortable_attributes` entries stay as
  # written and in order, and each declared name not already among them is appended. A schema
  # without `sortable:` gets no key here, so a value set on the server survives an apply.
  defp merge_declared_sortable_attributes(settings, schema_module) do
    case Scrypath.Schema.Metadata.sortable(schema_module) do
      [] ->
        settings

      declared ->
        explicit = settings |> Map.get(:sortable_attributes) |> List.wrap()

        present =
          for entry <- explicit, is_atom(entry) or is_binary(entry), into: MapSet.new() do
            to_string(entry)
          end

        appended =
          declared
          |> Enum.map(&to_string/1)
          |> Enum.reject(&MapSet.member?(present, &1))

        Map.put(settings, :sortable_attributes, explicit ++ appended)
    end
  end

  defp filterable_attributes_list(nil), do: []

  defp filterable_attributes_list(list) when is_list(list), do: list
  defp filterable_attributes_list(_), do: []

  defp filterable_covered_names(entries) do
    entries
    |> Enum.flat_map(fn
      entry when is_atom(entry) -> [Atom.to_string(entry)]
      entry when is_binary(entry) -> [entry]
      %{} = entry -> filterable_entry_names(entry)
      _ -> []
    end)
    |> MapSet.new()
  end

  defp filterable_entry_names(%{} = m) do
    patterns = Map.get(m, :attribute_patterns) || Map.get(m, "attributePatterns")

    cond do
      is_list(patterns) ->
        Enum.filter(patterns, &is_binary/1)

      is_binary(Map.get(m, :attribute)) ->
        [Map.get(m, :attribute)]

      is_binary(Map.get(m, "attribute")) ->
        [Map.get(m, "attribute")]

      is_atom(Map.get(m, :attribute)) ->
        [Atom.to_string(Map.get(m, :attribute))]

      true ->
        []
    end
  end

  defp filterable_name(attr) when is_atom(attr), do: Atom.to_string(attr)
  defp filterable_name(attr) when is_binary(attr), do: attr

  defp transform_filterable_for_faceting(entry, facet_names, covered) when is_binary(entry) do
    if MapSet.member?(facet_names, entry) do
      {facet_filterable_object_string(entry), MapSet.put(covered, entry)}
    else
      {entry, covered}
    end
  end

  defp transform_filterable_for_faceting(entry, facet_names, covered) when is_atom(entry) do
    name = Atom.to_string(entry)

    if MapSet.member?(facet_names, name) do
      {facet_filterable_object_string(name), MapSet.put(covered, name)}
    else
      {entry, covered}
    end
  end

  defp transform_filterable_for_faceting(%{} = m, facet_names, covered) do
    case attribute_string_from_filterable_entry(m) do
      nil ->
        {m, covered}

      name when is_binary(name) ->
        if MapSet.member?(facet_names, name) do
          {m, MapSet.put(covered, name)}
        else
          {m, covered}
        end
    end
  end

  defp attribute_string_from_filterable_entry(m) do
    patterns = Map.get(m, :attribute_patterns) || Map.get(m, "attributePatterns")

    cond do
      is_list(patterns) ->
        Enum.find(patterns, &is_binary/1)

      true ->
        case {Map.get(m, :attribute), Map.get(m, "attribute")} do
          {a, _} when is_atom(a) -> Atom.to_string(a)
          {b, _} when is_binary(b) -> b
          {nil, b} when is_binary(b) -> b
          _ -> nil
        end
    end
  end

  defp facet_filterable_object_string(name) when is_binary(name) do
    %{
      attribute_patterns: [name],
      features: %{
        facet_search: true,
        filter: %{equality: true, comparison: true}
      }
    }
  end

  defp facet_filterable_object(attr) when is_atom(attr) do
    attr
    |> Atom.to_string()
    |> facet_filterable_object_string()
  end

  @spec apply(module(), String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def apply(schema_module, index_name, config) do
    settings = resolve(schema_module, config)
    translated = translate_settings(settings)

    with {:ok, response} <- client(config).update_settings(index_name, translated, config),
         {:ok, task} <- TaskPayload.normalize(response) do
      {:ok,
       %{
         index: index_name,
         settings: settings,
         task: task
       }}
    end
  end

  defp client(config) do
    Keyword.get(config, :meilisearch_client) || Client
  end

  @doc """
  Expands synonym declarations from either Meilisearch-native map form (passthrough)
  or Scrypath list-of-groups sugar (bidirectional by default).

  TUNE-02: `[["nyc", "new york"]]` → `%{"nyc" => ["new york"], "new york" => ["nyc"]}`.
  `{groups, one_way: true}` disables bidirectional expansion (first term keys into rest).
  """
  @spec expand_synonyms(list() | map() | {list(), keyword()}) :: map()
  def expand_synonyms(groups), do: Wire.expand_synonyms(groups)

  @doc """
  Translates a canonical atom-snake settings map to Meilisearch-native camelCase
  string keys. Strips Scrypath meta keys (`*_strict?` suffix + explicit allowlist).
  Spreads `:__unrecognized__` bucket entries through last for forward-compatible
  passthrough of keys Scrypath does not model yet.
  """
  @spec translate_settings(map()) :: map()
  def translate_settings(canonical) when is_map(canonical) do
    Wire.translate(canonical)
  end

  defp maybe_normalize(%{__unrecognized__: _} = already_canonical), do: already_canonical

  defp maybe_normalize(map) when is_map(map), do: Scrypath.Options.normalize_settings(map)

  defp deep_merge(left, right) when is_map(left) and is_map(right) do
    Map.merge(left, right, fn _k, lv, rv ->
      if is_map(lv) and is_map(rv), do: deep_merge(lv, rv), else: rv
    end)
  end

  @doc """
  Applies a bounded live PATCH of Meilisearch index settings for **only**
  `synonyms`, `stop_words`, and `typo_tolerance`.

  Requires `acknowledge_live_index: true` in `config` (library callers must opt in
  explicitly). Settings must be passed under `settings:` as a map; other
  top-level keys are rejected before any HTTP call.

  On success returns `{:ok, %{index: ..., task: %{uid:, status:, raw: ...}}}`.
  **`verify_applied/3` is not invoked** on success.

  Telemetry: `[:scrypath, :settings, :hot_apply]` with metadata `:schema`, `:index`,
  `:families` (allow-listed keys touched), and stop metadata from the outcome.

  ## Errors

    * `{:error, :live_ack_required}` — missing `acknowledge_live_index: true`
    * `{:error, {:unsupported_hot_apply_keys, keys}}` — sorted unique atoms
    * `{:error, :empty_hot_apply_payload}` — only nil / empty allow-listed values
    * `{:error, {:hot_apply_failed, details}}` — HTTP, task wait, or invalid payload
  """
  @spec hot_apply(module(), String.t(), keyword()) ::
          {:ok, %{index: String.t(), task: map()}}
          | {:error, :live_ack_required}
          | {:error, :empty_hot_apply_payload}
          | {:error, {:unsupported_hot_apply_keys, [atom()]}}
          | {:error, {:hot_apply_failed, map()}}
  def hot_apply(schema_module, index_name, config)
      when is_binary(index_name) and is_list(config) do
    cond do
      Keyword.get(config, :acknowledge_live_index) != true ->
        {:error, :live_ack_required}

      true ->
        raw_settings = Keyword.get(config, :settings, %{})

        if is_map(raw_settings) do
          normalized = Options.normalize_settings(raw_settings)

          case hot_apply_subset(normalized) do
            {:error, _} = err ->
              err

            {:ok, subset} ->
              wire = translate_settings(subset)

              metadata = %{
                schema: schema_module,
                index: index_name,
                families: subset |> Map.keys() |> Enum.sort()
              }

              Telemetry.span([:scrypath, :settings, :hot_apply], metadata, fn ->
                result =
                  with {:ok, response} <- client(config).update_settings(index_name, wire, config),
                       {:ok, task_map} <- TaskPayload.normalize(response),
                       {:ok, waited} <- Tasks.wait_for_task(task_map, config) do
                    {:ok, %{index: index_name, task: public_hot_apply_task(waited)}}
                  else
                    {:error, reason} ->
                      {:error, {:hot_apply_failed, normalize_hot_apply_failure(reason)}}
                  end

                {result, Telemetry.stop_metadata(result)}
              end)
          end
        else
          {:error, {:hot_apply_failed, %{reason: :invalid_settings_payload}}}
        end
    end
  end

  defp hot_apply_subset(normalized) when is_map(normalized) do
    {unrec, core} = Map.pop(normalized, :__unrecognized__, %{})

    bad_core =
      core
      |> Map.keys()
      |> Enum.reject(&(&1 in @hot_apply_allowlist))

    bad_unrec =
      if map_size(unrec) == 0 do
        []
      else
        Enum.map(unrec, fn {k, _} -> hot_apply_unrecognized_key_atom(k) end)
      end

    bad = Enum.uniq(bad_core ++ bad_unrec)

    if bad != [] do
      {:error, {:unsupported_hot_apply_keys, Enum.sort(bad)}}
    else
      subset =
        core
        |> Map.take(@hot_apply_allowlist)
        |> Enum.reject(fn {_, v} -> is_nil(v) end)
        |> Map.new()

      if subset == %{} do
        {:error, :empty_hot_apply_payload}
      else
        {:ok, subset}
      end
    end
  end

  defp hot_apply_unrecognized_key_atom(k) when is_atom(k), do: k
  defp hot_apply_unrecognized_key_atom(k) when is_binary(k), do: k

  defp public_hot_apply_task(%OpTask{} = task) do
    task
    |> OpTask.to_public_sync()
    |> Map.put(:raw, task.raw)
  end

  defp normalize_hot_apply_failure({:http_error, status, body}) do
    %{type: :http, status: status, body: body}
  end

  defp normalize_hot_apply_failure({:task_failed, %OpTask{} = task}) do
    %{type: :task, task_uid: task.id, error: extract_task_error(task)}
  end

  defp normalize_hot_apply_failure({:timeout, %OpTask{} = task}) do
    %{type: :task, task_uid: task.id, error: :timeout}
  end

  defp normalize_hot_apply_failure({:cancelled, %OpTask{} = task}) do
    %{type: :task, task_uid: task.id, error: :cancelled}
  end

  defp normalize_hot_apply_failure({:invalid_task_payload, details}) do
    %{type: :invalid_task_payload, details: details}
  end

  defp normalize_hot_apply_failure(other) do
    %{type: :other, reason: inspect(other)}
  end

  defp extract_task_error(%OpTask{raw: raw}) when is_map(raw) do
    Map.get(raw, "error") || Map.get(raw, :error) || Map.get(raw, "message") || :unknown
  end

  defp extract_task_error(_), do: :unknown

  @doc """
  Reads applied Meilisearch settings via `Client.get_settings/2`, compares key-by-key
  against the declared+translated wire form, and returns drift if any. See
  `compute_drift/2` for what counts as equal.

  Returns:

    * `:ok` — declared keys all match applied values (declared-subset-of-applied semantics).
    * `{:error, {:settings_drift, [{key, declared, actual}, ...]}}` — one or more declared keys diverge or are missing from the applied settings.
    * `{:error, :index_not_found}` — applied-side index does not exist (Meilisearch 404).
    * `{:error, term()}` — other transport/runtime errors passed through.

  """
  @spec verify_applied(module(), String.t(), keyword()) ::
          :ok
          | {:error, {:settings_drift, [{binary() | atom(), term(), term()}]}}
          | {:error, :index_not_found}
          | {:error, term()}
  def verify_applied(schema_module, index_name, config) do
    declared_wire =
      schema_module
      |> resolve(config)
      |> translate_settings()

    case client(config).get_settings(index_name, config) do
      {:ok, applied_wire} ->
        case compute_drift(declared_wire, applied_wire) do
          [] -> :ok
          drift -> {:error, {:settings_drift, drift}}
        end

      {:error, {:http_error, 404, _body}} ->
        {:error, :index_not_found}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # Both sides compare with atoms written as strings, nested values included, and keys are
  # reported as strings. The set-valued keys ignore order and duplicates; every other key is
  # exact and ordered. Only declared keys are compared.
  @doc false
  @spec compute_drift(map(), map()) :: [{binary(), term(), term()}]
  def compute_drift(declared_wire, applied_wire)
      when is_map(declared_wire) and is_map(applied_wire) do
    applied = stringify_atoms(applied_wire)

    declared_wire
    |> stringify_atoms()
    |> Enum.reduce([], fn {key, declared_value}, acc ->
      case Map.fetch(applied, key) do
        {:ok, applied_value} ->
          if same_setting?(key, declared_value, applied_value),
            do: acc,
            else: [{key, declared_value, applied_value} | acc]

        :error ->
          [{key, declared_value, :not_present} | acc]
      end
    end)
    |> Enum.reverse()
  end

  defp same_setting?(key, declared, applied)
       when key in @set_valued_keys and is_list(declared) and is_list(applied),
       do: MapSet.new(declared) == MapSet.new(applied)

  defp same_setting?(_key, declared, applied), do: declared === applied

  # Not a JSON round trip: a term JSON cannot carry passes through and shows up as drift.
  defp stringify_atoms(value) when value in [nil, true, false], do: value
  defp stringify_atoms(value) when is_atom(value), do: Atom.to_string(value)
  defp stringify_atoms(value) when is_list(value), do: Enum.map(value, &stringify_atoms/1)
  defp stringify_atoms(value) when is_struct(value), do: value

  defp stringify_atoms(value) when is_map(value) do
    Map.new(value, fn {key, nested} -> {stringify_key(key), stringify_atoms(nested)} end)
  end

  defp stringify_atoms(value), do: value

  defp stringify_key(key) when is_atom(key), do: Atom.to_string(key)
  defp stringify_key(key), do: key
end
