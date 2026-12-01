defmodule Scrypath.Oban.Inspect do
  @moduledoc false
  @compile {:no_warn_undefined, [Oban, Oban.Job, Oban.Repo]}

  import Ecto.Query, only: [from: 2]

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

  @fields [
    :id,
    :state,
    :worker,
    :queue,
    :args,
    :errors,
    :attempt,
    :max_attempts,
    :completed_at,
    :scheduled_at,
    :attempted_at
  ]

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
      :oban -> read_queue(schema_module, config)
      _other -> {:ok, not_observed(:sync_mode)}
    end
  end

  defp read_queue(schema_module, config) do
    inspector = Keyword.get(config, :oban_inspector)
    jobs = Keyword.get(config, :oban_jobs)

    cond do
      is_atom(inspector) and not is_nil(inspector) ->
        with {:ok, inspected} <- inspector.list_jobs(schema_module, config),
             do: {:ok, observed(inspected, [])}

      is_list(jobs) ->
        {:ok, observed(jobs, [])}

      true ->
        read_table(schema_module, config)
    end
  end

  defp read_table(schema_module, config) do
    with {:ok, conf} <- instance(config),
         :ok <- supported_engine(conf) do
      read_states(conf, scoped_query(schema_module, config))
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

  defp read_states(conf, query) do
    {jobs, cut} =
      Enum.reduce(@states, {%{}, []}, fn state, {jobs, cut} ->
        {rows, extra} = conf |> Oban.Repo.all(state_query(query, state)) |> Enum.split(@limit)
        jobs = Enum.reduce(rows, jobs, &Map.put(&2, &1.id, &1))

        {jobs, if(extra == [], do: cut, else: [list_for(state) | cut])}
      end)

    {:ok, observed(jobs |> Map.values() |> Enum.sort_by(& &1.id, :desc), cut)}
  end

  # One row past the limit says whether the list was cut.
  defp state_query(query, state) do
    from(job in query,
      where: job.state == ^state,
      order_by: [desc: job.id],
      limit: ^(@limit + 1),
      select: map(job, ^@fields)
    )
  end

  defp list_for(state) when state in ["scheduled", "available", "executing"], do: :pending
  defp list_for("retryable"), do: :retrying
  defp list_for(state) when state in ["cancelled", "discarded"], do: :failed
  defp list_for("completed"), do: nil

  defp observed(jobs, cut) do
    lists = Enum.filter(@lists, &(&1 in cut))

    %{
      jobs: jobs,
      observed?: true,
      not_observed_reason: nil,
      truncated?: lists != [],
      truncated_lists: lists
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
