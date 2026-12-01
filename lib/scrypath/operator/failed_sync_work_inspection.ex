defmodule Scrypath.Operator.FailedSyncWorkInspection do
  @moduledoc """
  Opt-in enriched result from `Scrypath.failed_sync_work/2` when
  `reason_class_counts: true` is passed in operator options.

  `entries` is the same row list used to compute `counts`, so triage views stay
  consistent with the rollup totals.

  ## Backend history

  `backend` says what the Meilisearch task history read left out. The read takes
  the newest tasks of each status, at most 1,000 failed ones
  (`task_history_limit:` changes the number).

  - `truncated?` — true when older tasks of any status were not read. This is
    normal on a busy index and does not mean something is wrong. It matches
    `backend.truncated?` on `Scrypath.Operator.Status` for the same history.
  - `truncated_lists` — `[:failed]` when `entries` holds only the newest failed
    Meilisearch tasks, so the counts are lower bounds; otherwise `[]`, and every
    failed task Meilisearch still retains is in `entries`. Cancelled tasks are not
    failed work and do not count here.

  A struct built by hand defaults to a complete history.

  ## Queue observation

  `queue` says what the Oban queue read observed, with the same keys as the queue
  section of `Scrypath.Operator.Status`: `observed?`, `not_observed_reason`,
  `truncated?` and `truncated_lists`. In `:oban` mode, `observed?: false` means
  `entries` holds Meilisearch rows only and says nothing about queued work. In
  `:inline` and `:manual` mode the queue is not used, so `observed?` is false
  with the reason `:sync_mode`. A struct built by hand defaults to an observed,
  complete queue.
  """

  alias Scrypath.Operator.FailedWork
  alias Scrypath.Operator.ReasonClassCounts

  @enforce_keys [:entries, :counts]
  defstruct [
    :entries,
    :counts,
    backend: %{truncated?: false, truncated_lists: []},
    queue: %{observed?: true, not_observed_reason: nil, truncated?: false, truncated_lists: []}
  ]

  @type backend :: %{truncated?: boolean(), truncated_lists: [:failed]}

  @type queue :: %{
          observed?: boolean(),
          not_observed_reason: atom() | nil,
          truncated?: boolean(),
          truncated_lists: [:pending | :retrying | :failed]
        }

  @type t :: %__MODULE__{
          entries: [FailedWork.t()],
          counts: ReasonClassCounts.t(),
          backend: backend(),
          queue: queue()
        }
end
