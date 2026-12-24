defmodule ScrypathOps.Catalog.Stories.Screens.SearchHealth do
  # The whole Search health page inside the operator shell, over `SearchHealth.screen/1`, the one
  # function the LiveView renders. A static render: buttons and links do nothing here (the mounted
  # behavior is the journey test and the 4002 preview).
  #
  # `variations/0` runs when the storybook backend compiles with no application started, so it only
  # calls pure code (`Posture.observe/2` over each scenario's own options, then
  # `ScrypathOps.Posture.build/3`).
  use PhoenixStorybook.Story, :component

  alias ScrypathOps.Catalog.Provenance
  alias ScrypathOps.Posture

  @mounted "Mounted scrypath_ops/test/scrypath_ops_web/live/posture_live_test.exs"

  def function, do: &ScrypathOpsWeb.Components.SearchHealth.screen/1
  def container, do: ScrypathOps.Catalog.Frames.screen()
  def job, do: "JOB-03"
  def covers, do: [ScrypathOpsWeb.PostureLive]

  # What each variation claims, for the contract test; the storybook does not print it.
  def provenance do
    Provenance.table([
      {:shopadelic_failed_journey, "Shopadelic", @mounted},
      {:wikily_unconfigured, "Wikily", @mounted}
    ])
  end

  def variations do
    now = ScrypathFixtures.preview_epoch()

    for {id, description} <- [
          {:shopadelic_failed_journey,
           "Shopadelic has failed sync work. The verdict says Failed and the schema card links to the failed work."},
          {:wikily_unconfigured,
           "Wikily has no schemas set up, so the page shows the setup empty state."}
        ] do
      scenario = ScrypathFixtures.Scenarios.get!(id, now)
      summary = posture(scenario, now)

      %Variation{
        id: id,
        description: description,
        attributes: %{
          mount_path: "/ops",
          flash: %{},
          shell: :ops,
          page_title: "Search health",
          summary: summary,
          rows: Posture.sort_by_urgency(summary.rows),
          now: now
        }
      }
    end
  end

  # The same three-way input `Posture.summary/4` hands to `Posture.build/3`, with the scan replaced
  # by direct `Posture.observe/2` calls (one allowlisted schema per scenario, so no sort).
  defp posture(scenario, now) do
    input =
      cond do
        scenario.allowlist == [] ->
          :unconfigured

        not Keyword.has_key?(scenario.scrypath_opts, :backend) ->
          :missing_backend

        true ->
          for mod <- scenario.allowlist,
              do:
                {mod,
                 Posture.observe(
                   mod,
                   ScrypathOps.Catalog.DiagnosisFixture.options(scenario.scrypath_opts)
                 )}
      end

    Posture.build(input, now, nil)
  end
end
