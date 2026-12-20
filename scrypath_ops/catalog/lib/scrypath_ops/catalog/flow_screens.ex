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
         "The whole Failed sync page, with the app's header, the summary and filters, the rows and the link to Sync and index.",
         [
           "Open Search health and follow the failed schema to its failed sync work.",
           "Read the five items: four jobs offer Retry, and the failed Meilisearch task says why it cannot be retried.",
           "Retry the failed job. A receipt names the replacement job and keeps the original failure.",
           "Follow Check sync status to Sync and index with the same schema.",
           "Refresh Retry status and Document freshness until the retry reads verified."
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
