defmodule ScrypathOps.Catalog.Stories.Areas.HealthVerdict do
  # The verdict at the top of Search health, over the same function component the page renders.
  #
  # `variations/0` runs when the storybook backend compiles, with no application started, so it only
  # calls pure code: `Posture.observe/2` over each scenario's own options, then
  # `ScrypathOps.Posture.build/3`. Never `Posture.summary` or `Posture.scan` here: they need
  # `ScrypathOps.TaskSupervisor` and the compile would fail.
  use PhoenixStorybook.Story, :component

  alias ScrypathOps.Catalog.Provenance
  alias ScrypathOps.Posture

  @mounted "Mounted scrypath_ops/test/scrypath_ops_web/live/posture_live_test.exs"

  def function, do: &ScrypathOpsWeb.Components.SearchHealth.health_verdict/1
  def container, do: ScrypathOps.Catalog.Frames.full_width()
  def job, do: "JOB-03"
  def covers, do: [ScrypathOpsWeb.PostureLive]

  # What each variation claims, for the contract test; the storybook does not print it.
  def provenance do
    Provenance.table([
      {:shopadelic_failed_journey, "Shopadelic", @mounted},
      {:shopadelic_settings_aligned, "Shopadelic", "render only"},
      {:wikily_unconfigured, "Wikily", "render only"},
      {:wikily_missing_backend, "Wikily", "render only"},
      {:logistify_unreadable_backend, "Logistify", "render only"}
    ])
  end

  def variations do
    now = ScrypathFixtures.preview_epoch()

    for {id, description} <- [
          {:shopadelic_failed_journey,
           "Sync jobs and tasks have failed. The verdict says Failed."},
          {:shopadelic_settings_aligned,
           "Nothing has failed. The verdict says no sync failures were found."},
          {:wikily_unconfigured,
           "Wikily has no schemas set up, so the verdict area shows the setup empty state."},
          {:wikily_missing_backend,
           "Wikily has no search backend set up, so the verdict area shows that empty state."},
          {:logistify_unreadable_backend,
           "Logistify's search backend can't be reached. The check could not finish, and the verdict says so."}
        ] do
      scenario = ScrypathFixtures.Scenarios.get!(id, now)

      %Variation{
        id: id,
        description: description,
        attributes: %{
          summary: posture(scenario, now),
          sync_mode: Keyword.get(scenario.scrypath_opts, :sync_mode, :inline)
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
