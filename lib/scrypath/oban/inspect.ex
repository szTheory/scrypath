defmodule Scrypath.Oban.Inspect do
  @moduledoc false
  @compile {:no_warn_undefined, [Oban, Oban.Job, Oban.Repo]}

  import Ecto.Query, only: [from: 2, where: 3]

  alias Scrypath.Config

  @upsert_worker "Scrypath.Oban.UpsertWorker"
  @delete_worker "Scrypath.Oban.DeleteWorker"
  @related_worker "Scrypath.Sync.RelatedWorker"
  @workers [@upsert_worker, @delete_worker, @related_worker]

  # Only the engines the reader is proven on. A table read through another engine could be
  # the wrong one, and an empty answer from it would read as a clear queue.
  @engines [Oban.Engines.Basic, Oban.Engines.Lite]

  # One query per state, in the order a job usually moves through them, so a job that moves
  # while the reads run is still seen; the later read of one job wins. `suspended` is never
  # queried because older Postgres enums do not have it.
  @states ~w(scheduled available executing retryable cancelled discarded completed)

  @limit 500
  @lists [:pending, :retrying, :failed]

  # Only the last success is read from the completed jobs, and only among the newest ids:
  # looking through every completed job would scan most of a busy table.
  @completed_window 100_000

  @query_timeout_ms 2_000
  @total_budget_ms 5_000

  # Pending jobs are only counted, so their args and errors are never loaded.
  @pending_fields [:id, :state, :worker, :queue]
  @failed_fields @pending_fields ++
                   [:args, :errors, :attempt, :max_attempts, :attempted_at, :scheduled_at]
  @completed_fields @pending_fields ++ [:completed_at]

  # The only job args that leave this module; a retry reads them. They are compared as
  # stored strings, so no atom is created from job data.
  @safe_args ~w(operation schema backend index document_ids document_count repo fan_out)

  @type not_observed_reason ::
          :sync_mode | :oban_not_available | :no_running_instance | :unsupported_engine

  @type observation :: %{
          jobs: [map()],
          observed?: boolean(),
          not_observed_reason: not_observed_reason() | nil,
          truncated?: boolean(),
          truncated_lists: [:pending | :retrying | :failed]
        }

  @doc """
  Reads the schema's sync jobs in `:oban` mode, or says why they were not read.

  `opts` may carry `:oban_inspector` or `:oban_jobs`. A non-nil inspector wins, then a job
  list (an empty one included), then the running Oban instance's `oban_jobs` table.
  """
  @spec read(module(), keyword(), keyword()) :: {:ok, observation()} | {:error, term()}
  def read(schema_module, config, opts) do
    config = Keyword.merge(config, Keyword.take(opts, [:oban_jobs, :oban_inspector]))

    case Keyword.fetch!(config, :sync_mode) do
      :oban -> read_queue(schema_module, config, Keyword.get(opts, :diagnosis, false))
      _other -> {:ok, not_observed(:sync_mode)}
    end
  end

  defp read_queue(schema_module, config, diagnosis?) do
    inspector = Keyword.get(config, :oban_inspector)
    jobs = Keyword.get(config, :oban_jobs)

    cond do
      is_atom(inspector) and not is_nil(inspector) ->
        with {:ok, inspected} <- inspector.list_jobs(schema_module, config),
             do: {:ok, observed(inspected, [])}

      is_list(jobs) ->
        {:ok, observed(jobs, [])}

      true ->
        read_table(schema_module, config, diagnosis?)
    end
  end

  defp read_table(schema_module, config, diagnosis?) do
    with {:ok, conf} <- instance(config),
         :ok <- supported_engine(conf) do
      read_states(conf, scoped_query(schema_module, config), diagnosis?)
    else
      {:not_observed, reason} -> {:ok, not_observed(reason)}
    end
  end

  # The running instance is the only source of the repo and the prefix. Guessing either
  # could read an empty table and report a clear queue.
  defp instance(config) do
    if Code.ensure_loaded?(Oban) do
      {:ok, Oban.config(Config.oban_module(config))}
    else
      {:not_observed, :oban_not_available}
    end
  rescue
    # RuntimeError: no instance of that name is running. ArgumentError: Oban is not started.
    _error in [RuntimeError, ArgumentError] -> {:not_observed, :no_running_instance}
  end

  defp supported_engine(%{engine: engine}) when engine in @engines, do: :ok
  defp supported_engine(_conf), do: {:not_observed, :unsupported_engine}

  # Portable on purpose: a JSON path and `in` work on Postgres and SQLite alike. A related
  # job names the schema that owns the fan-out and carries no index, so only the other two
  # workers are narrowed to the current index. No queue filter: a queue can be renamed.
  defp scoped_query(schema_module, config) do
    schema_name = Atom.to_string(schema_module)
    index = Config.fetch_backend!(config).index_name(schema_module, config)

    from(job in Oban.Job,
      where: job.worker in ^@workers,
      where: job.args["schema"] == ^schema_name,
      where: job.worker == ^@related_worker or job.args["index"] == ^index
    )
  end

  defp read_states(conf, query, diagnosis?) do
    deadline = now_ms() + total_budget_ms()

    @states
    |> Enum.reduce_while({:ok, %{}, []}, fn state, {:ok, jobs, cut} ->
      case read_state(state, conf, query, deadline) do
        {:ok, rows, marks} ->
          {:cont, {:ok, Enum.reduce(rows, jobs, &Map.put(&2, &1.id, &1)), marks ++ cut}}

        {:error, info} ->
          {:halt, {:error, {:oban_queue_read_failed, info}}}
      end
    end)
    |> case do
      {:ok, jobs, cut} ->
        newest_first = jobs |> Map.values() |> Enum.sort_by(& &1.id, :desc)
        result = observed(Enum.map(newest_first, &safe_job/1), cut)

        result =
          if diagnosis?,
            do: Map.put(result, :success_cuts, Enum.filter(cut, &(&1 == :older_completed))),
            else: result

        {:ok, result}

      {:error, _reason} = error ->
        error
    end
  end

  # Returns the rows of one state and what had to be left out of them.
  defp read_state("completed", conf, query, deadline) do
    newest = from(job in Oban.Job, order_by: [desc: job.id], limit: 1, select: job.id)

    case fetch(conf, newest, deadline) do
      {:ok, []} -> {:ok, [], []}
      {:ok, [id]} -> read_last_completed(conf, query, id - @completed_window, deadline)
      {:error, _info} = error -> error
    end
  end

  # One row past the limit says whether the list was cut.
  defp read_state(state, conf, query, deadline) do
    fields = if list_for(state) == :pending, do: @pending_fields, else: @failed_fields

    with {:ok, rows} <- fetch(conf, state_query(query, state, @limit + 1, fields), deadline) do
      {kept, extra} = Enum.split(rows, @limit)
      {:ok, kept, if(extra == [], do: [], else: [list_for(state)])}
    end
  end

  # No success among the newest ids while older rows exist means "not looked at", which is
  # reported as a partial history instead of "there is none".
  defp read_last_completed(conf, query, floor, deadline) do
    inside =
      query
      |> state_query("completed", 1, @completed_fields)
      |> where([job], job.id > ^floor)

    older = from(job in Oban.Job, where: job.id <= ^floor, limit: 1, select: job.id)

    with {:ok, []} <- fetch(conf, inside, deadline),
         {:ok, older_ids} <- fetch(conf, older, deadline) do
      {:ok, [], if(older_ids == [], do: [], else: [:older_completed])}
    else
      {:ok, rows} -> {:ok, rows, []}
      {:error, _info} = error -> error
    end
  end

  defp state_query(query, state, limit, fields) do
    from(job in query,
      where: job.state == ^state,
      order_by: [desc: job.id],
      limit: ^limit,
      select: map(job, ^fields)
    )
  end

  # Every query has its own timeout inside one budget for the whole read, so a slow table
  # fails the call instead of holding it.
  defp fetch(conf, query, deadline) do
    case deadline - now_ms() do
      remaining when remaining <= 0 -> {:error, %{exception: nil, code: :timeout}}
      remaining -> run_query(conf, query, min(@query_timeout_ms, remaining))
    end
  end

  # An error names the exception and a code and nothing else: a message can carry
  # connection details or job data.
  defp run_query(conf, query, timeout) do
    started = now_ms()

    try do
      {:ok, Oban.Repo.all(conf, query, timeout: timeout)}
    rescue
      exception ->
        code = error_code(exception, now_ms() - started >= timeout)
        {:error, %{exception: exception.__struct__, code: code}}
    catch
      :exit, reason -> {:error, exit_info(reason)}
    end
  end

  # A statement the database cancelled is a timeout, and so is a query that used its time.
  defp error_code(%{postgres: %{code: :query_canceled}}, _timed_out?), do: :timeout
  defp error_code(_exception, true), do: :timeout
  defp error_code(%{postgres: %{code: code}}, false) when is_atom(code), do: code
  defp error_code(_exception, false), do: nil

  defp exit_info({:timeout, _call}), do: %{exception: nil, code: :timeout}

  defp exit_info({%{__exception__: true, __struct__: module}, _stack}),
    do: %{exception: module, code: nil}

  defp exit_info(_reason), do: %{exception: nil, code: :exit}

  defp now_ms, do: System.monotonic_time(:millisecond)

  # Tests shorten the budget through the process dictionary; there is no option for it.
  defp total_budget_ms, do: Process.get({__MODULE__, :total_budget_ms}, @total_budget_ms)

  # A job's args can hold a Meilisearch URL or a document snapshot, and a stored error
  # holds stack frames. Callers get the safe args and the first line of the last error.
  defp safe_job(%{args: args, errors: errors} = job),
    do: %{job | args: safe_args(args), errors: last_error_line(errors)}

  defp safe_job(job), do: job

  defp safe_args(args) when is_map(args), do: Map.take(args, @safe_args)
  defp safe_args(_args), do: %{}

  defp last_error_line(errors) when is_list(errors) do
    case List.last(errors) do
      %{"error" => text} when is_binary(text) ->
        [%{"error" => text |> String.split(["\r\n", "\n", "\r"], parts: 2) |> hd()}]

      _other ->
        []
    end
  end

  defp last_error_line(_errors), do: []

  defp list_for(state) when state in ["scheduled", "available", "executing"], do: :pending
  defp list_for("retryable"), do: :retrying
  defp list_for(state) when state in ["cancelled", "discarded"], do: :failed

  # `cut` names every part of the history that was left out. An older completed job is not
  # in any list, so it makes the history partial without naming one.
  defp observed(jobs, cut) do
    %{
      jobs: jobs,
      observed?: true,
      not_observed_reason: nil,
      truncated?: cut != [],
      truncated_lists: Enum.filter(@lists, &(&1 in cut))
    }
  end

  defp not_observed(reason) do
    %{
      jobs: [],
      observed?: false,
      not_observed_reason: reason,
      truncated?: false,
      truncated_lists: []
    }
  end
end
