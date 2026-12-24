defmodule ScrypathOps.Catalog.FlowScreens do
  @moduledoc false

  # The rendered screens behind a flow story, wrapped only so the flow's page doc has a home. The
  # storybook reads a component function's `@doc` as the page header, and a story `.exs` is compiled
  # in memory where `Code.fetch_docs/1` cannot find it, so the wrapper lives here, compiled to disk.
  # Each clause renders the screen for one step, so a flow page has one frame per step and the
  # frame heading is that step's name. The screen stories keep the real components' own docs.

  use Phoenix.Component

  import ScrypathOpsWeb.OpsUi, only: [ops_page_header: 1]

  alias ScrypathOps.Catalog.FlowDoc
  alias ScrypathOpsWeb.Components.FailedSync
  alias ScrypathOpsWeb.Components.Recovery
  alias ScrypathOpsWeb.Components.SearchHealth
  alias ScrypathOpsWeb.Layouts

  require FlowDoc

  @doc FlowDoc.header(
         "Shopadelic's product search is failing, so shoppers may not find products. The on-call engineer needs to find what broke, retry the right job, and confirm the products are searchable again.",
         [
           {"Find the failing schema", "shopadelic-failed-journey-find-schema"},
           {"Read the failed sync", "shopadelic-failed-journey-read-work"},
           {"Retry the sync job", "shopadelic-failed-journey-retry"},
           {"Follow up on the retry", "shopadelic-failed-journey-follow-retry"},
           {"Confirm the products are searchable", "shopadelic-failed-journey-confirm"}
         ]
       )
  def job_03_on_call_recovers_failed_sync(%{step: :find_schema} = assigns),
    do: SearchHealth.screen(assigns)

  def job_03_on_call_recovers_failed_sync(%{step: step} = assigns)
      when step in [:read_work, :retry],
      do: FailedSync.screen(assigns)

  def job_03_on_call_recovers_failed_sync(%{step: :follow_retry} = assigns) do
    ~H"""
    <Layouts.app
      mount_path={@mount_path}
      flash={%{}}
      shell={:ops}
      page_title="Sync and index"
      ops_main_width={:wide}
    >
      <.ops_page_header
        title="Sync and index"
        subtitle="Follow the retry to Meilisearch and check whether its documents are in the active index."
      />
      <Recovery.recovery_status view={@view} now={@now} mount_path={@mount_path} />
    </Layouts.app>
    """
  end

  def job_03_on_call_recovers_failed_sync(%{step: :confirm} = assigns) do
    ~H"""
    <Layouts.app
      mount_path={@mount_path}
      flash={%{}}
      shell={:ops}
      page_title="Sync and index"
      ops_main_width={:wide}
    >
      <.ops_page_header
        title="Sync and index"
        subtitle="Follow the retry to Meilisearch and check whether its documents are in the active index."
      />
      <Recovery.recovery_status view={@view} now={@now} mount_path={@mount_path} />
      <Recovery.document_freshness view={@view} now={@now} />
    </Layouts.app>
    """
  end
end
