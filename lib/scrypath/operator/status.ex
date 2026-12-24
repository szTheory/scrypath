defmodule Scrypath.Operator.Status do
  @moduledoc """
  Read-only sync visibility returned by `Scrypath.sync_status/2`.

  Status keeps backend-side and queue-side observations distinct so queued or
  retryable work never reads like completed backend visibility.

  ## Backend history

  The backend section reads Meilisearch's task history for the index one status at
  a time: the newest unfinished tasks, then the newest failed, cancelled and
  succeeded ones, at most 1,000 of each (`task_history_limit:` changes the
  number). Cancelled tasks are listed under `failed`.

  - `truncated?` — true when any of those reads left older tasks out. A busy index
    soon holds more than 1,000 succeeded tasks, so this is normal and does not
    mean something is wrong.
  - `truncated_lists` — which of `:pending` and `:failed` hold only the newest
    tasks, so their length is a lower bound. An empty list that is not named here
    is a complete answer.

  "Complete" means complete within the tasks Meilisearch still retains. Swapping
  two indexes moves each task history to the other name. An API key scoped to
  indexes must include this one; otherwise the call returns
  `{:error, {:task_history_not_visible, %{index_uid: uid}}}`.

  ## Queue observation

  In `:oban` mode the queue section is read from the running Oban instance's
  `oban_jobs` table (the Basic and Lite engines). Empty queue lists mean "no such
  jobs found at read time" only when `observed?` is true. Each state is read
  newest first by id, at most 500 jobs; `last_succeeded` is the newest completed
  job by id among the newest 100,000 jobs.

  - `observed?` — whether the queue was read.
  - `not_observed_reason` — why it was not: `:sync_mode` (`:inline` and `:manual`
    do not use the queue), `:oban_not_available`, `:no_running_instance` or
    `:unsupported_engine`; `nil` when it was read.
  - `truncated?` — true when part of the queue history was left out.
  - `truncated_lists` — which of `:pending`, `:retrying` and `:failed` hold only the
    newest jobs. It can be empty while `truncated?` is true: the last success was
    then looked for only among the newest jobs.

  A read that was tried and failed returns
  `{:error, {:oban_queue_read_failed, %{exception: module, code: atom}}}`.
  """

  alias Scrypath.Config
  alias Scrypath.Meilisearch.Tasks
  alias Scrypath.Oban.Inspect
  alias Scrypath.Operator.State

  @enforce_keys [:schema, :mode, :index]
  defstruct [
    :schema,
    :mode,
    :index,
    backend: %{
      truncated?: false,
      truncated_lists: [],
      pending: [],
      failed: [],
      last_succeeded: nil
    },
    queue: %{
      observed?: false,
      not_observed_reason: nil,
      truncated?: false,
      truncated_lists: [],
      pending: [],
      retrying: [],
      failed: [],
      last_succeeded: nil
    }
  ]

  @type section :: %{
          optional(:observed?) => boolean(),
          optional(:not_observed_reason) => atom() | nil,
          optional(:truncated?) => boolean(),
          optional(:truncated_lists) => [:pending | :retrying | :failed],
          pending: [State.t()],
          retrying: [State.t()],
          failed: [State.t()],
          last_succeeded: State.t() | nil
        }

  @type backend_section :: %{
          optional(:truncated?) => boolean(),
          optional(:truncated_lists) => [:pending | :failed],
          pending: [State.t()],
          failed: [State.t()],
          last_succeeded: State.t() | nil
        }

  @type t :: %__MODULE__{
          schema: module(),
          mode: :inline | :manual | :oban | atom(),
          index: String.t(),
          backend: backend_section(),
          queue: section()
        }

  @spec new(keyword()) :: t()
  def new(attrs) when is_list(attrs) do
    struct!(__MODULE__, attrs)
  end

  @spec fetch(module(), keyword(), keyword()) :: {:ok, t()} | {:error, term()}
  def fetch(schema_module, config, operator_opts) do
    backend = Config.fetch_backend!(config)
    index = backend.index_name(schema_module, config)

    with {:ok, history} <- backend_history(config, operator_opts, index),
         {:ok, queue} <- Inspect.read(schema_module, config, operator_opts) do
      {:ok,
       new(
         schema: schema_module,
         mode: Keyword.fetch!(config, :sync_mode),
         index: index,
         backend: summarize_backend(history),
         queue: summarize_queue(queue)
       )}
    end
  end

  @doc false
  def backend_history(config, operator_opts, index, opts \\ []) do
    case Config.fetch_backend!(config) do
      Scrypath.Meilisearch ->
        config
        |> Keyword.merge(Keyword.take(operator_opts, [:meilisearch_tasks, :task_history_limit]))
        |> then(&Tasks.read_history(index, &1, opts))

      backend ->
        {:error, {:unsupported_operator_backend, backend}}
    end
  end

  @doc false
  def summarize_backend(%{tasks: tasks, cut_windows: cut_windows}) do
    states = Enum.map(tasks, &State.from_backend_task/1)

    %{
      truncated?: cut_windows != [],
      truncated_lists: truncated_lists(cut_windows),
      pending: Enum.filter(states, &(&1.state == :pending)),
      failed: Enum.filter(states, &(&1.state == :failed)),
      last_succeeded: last_completed(states)
    }
  end

  # The failed list holds cancelled tasks too, so either window cuts it. A cut list stays
  # named even when it ended up empty, so that an unnamed empty list is a complete answer.
  defp truncated_lists(cut_windows) do
    for {list, windows} <- [pending: [:pending], failed: [:failed, :canceled]],
        Enum.any?(windows, &(&1 in cut_windows)),
        do: list
  end

  # Whether the queue was observed comes from the read itself: a read that found no jobs
  # is an observation, a queue that was not read is not.
  @doc false
  def summarize_queue(read) do
    states = Enum.map(read.jobs, &State.from_queue_job/1)

    %{
      observed?: read.observed?,
      not_observed_reason: read.not_observed_reason,
      truncated?: read.truncated?,
      truncated_lists: read.truncated_lists,
      pending: Enum.filter(states, &(&1.state == :queued)),
      retrying: Enum.filter(states, &(&1.state == :retrying)),
      failed: Enum.filter(states, &(&1.state == :failed)),
      last_succeeded: last_completed(states)
    }
  end

  defp last_completed(states) do
    states
    |> Enum.filter(&(&1.state == :completed))
    |> Enum.sort_by(&completion_sort_key/1, {:desc, DateTime})
    |> List.first()
  end

  defp completion_sort_key(%State{at: %DateTime{} = at}), do: at
  defp completion_sort_key(%State{}), do: ~U[0001-01-01 00:00:00Z]
end
