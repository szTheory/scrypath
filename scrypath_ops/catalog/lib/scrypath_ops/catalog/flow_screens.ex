defmodule ScrypathOps.Catalog.FlowScreens do
  @moduledoc false

  # The rendered screen behind each flow story, wrapped only so the flow's page doc has a home. The
  # storybook reads a component function's `@doc` as the page header, and a story `.exs` is compiled
  # in memory where `Code.fetch_docs/1` cannot find it, so the wrapper lives here, compiled to disk.
  # The screen story keeps the real component's own doc.

  alias ScrypathOps.Catalog.FlowDoc
  alias ScrypathOpsWeb.Components.FailedSync

  require FlowDoc

  @doc FlowDoc.header(
         "Shopadelic's product search is failing. The on-call engineer finds the broken sync work, retries the right job, and confirms the records are searchable again.",
         [
           "Find the failing schema",
           "Read the failed work",
           "Retry the job",
           "Follow the retry",
           "Confirm search is healthy"
         ]
       )
  def job_03_on_call_recovers_failed_sync(assigns), do: FailedSync.screen(assigns)

  # The storybook reads a component function's declared attributes and slots from `__components__/0`.
  # The wrapper declares none; this entry keeps that lookup quiet, and the catalog's coverage
  # inventory sees exactly the wrapper the flow story uses.
  def __components__ do
    %{job_03_on_call_recovers_failed_sync: %{attrs: [], slots: []}}
  end
end
