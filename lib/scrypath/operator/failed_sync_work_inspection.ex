defmodule Scrypath.Operator.FailedSyncWorkInspection do
  @moduledoc """
  Opt-in enriched result from `Scrypath.failed_sync_work/2` when
  `reason_class_counts: true` is passed in operator options.

  `entries` is the same row list used to compute `counts`, so triage views stay
  consistent with the rollup totals.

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
    queue: %{observed?: true, not_observed_reason: nil, truncated?: false, truncated_lists: []}
  ]

  @type queue :: %{
          observed?: boolean(),
          not_observed_reason: atom() | nil,
          truncated?: boolean(),
          truncated_lists: [:pending | :retrying | :failed]
        }

  @type t :: %__MODULE__{
          entries: [FailedWork.t()],
          counts: ReasonClassCounts.t(),
          queue: queue()
        }
end
