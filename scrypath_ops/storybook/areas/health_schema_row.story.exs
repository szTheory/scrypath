defmodule ScrypathOps.Catalog.Stories.Areas.HealthSchemaRow do
  # One schema's card on Search health, over the same function component the page renders.
  #
  # Every variation is a real row: `Posture.observe/2` over the scenario's own options, built
  # into a posture by `ScrypathOps.Posture.build/3`, then the one row it holds. `variations/0` runs
  # when the storybook backend compiles with no application started, so it never calls
  # `Posture.summary`, `Posture.scan` or anything that needs `ScrypathOps.TaskSupervisor`.
  #
  # One variation per distinct row state the fixtures reach. `logistify_deep_queue` is not used: its
  # pending count comes through a fake Oban inspector that the real one (capped at 100 rows) could
  # not produce.
  use PhoenixStorybook.Story, :component

  alias ScrypathOps.Catalog.Provenance
  alias ScrypathOps.Posture

  @mounted "Mounted scrypath_ops/test/scrypath_ops_web/live/posture_live_test.exs"

  def function, do: &ScrypathOpsWeb.Components.SearchHealth.health_schema_row/1
  def container, do: ScrypathOps.Catalog.Frames.full_width()
  def job, do: "JOB-03"
  def covers, do: [ScrypathOpsWeb.PostureLive]

  # What each variation claims, for the contract test; the storybook does not print it.
  def provenance do
    Provenance.table([
      {:shopadelic_failed_journey_failed, "Shopadelic", @mounted},
      {:wikily_first_delete_failed_backend_failed, "Wikily", @mounted},
      {:shopadelic_settings_aligned_clear, "Shopadelic", @mounted},
      {:logistify_long_history_partial, "Logistify", @mounted},
      {:logistify_unreadable_backend_not_checked, "Logistify", @mounted}
    ])
  end

  def variations do
    now = ScrypathFixtures.preview_epoch()

    for {id, scenario_id, description} <- [
          {:shopadelic_failed_journey_failed, :shopadelic_failed_journey,
           "A schema with failed sync jobs and tasks. The card says Failed and links to its failed work."},
          {:wikily_first_delete_failed_backend_failed, :wikily_first_delete_failed,
           "A schema whose first delete failed on the backend. The card says Failed and links to its failed work."},
          {:shopadelic_settings_aligned_clear, :shopadelic_settings_aligned,
           "Settings match and nothing is waiting. Both sources were checked and are empty, so the card says Clear."},
          {:logistify_long_history_partial, :logistify_long_history,
           "More than 1,000 succeeded tasks. Only part of the history is read, which is normal, so the card says Clear."},
          {:logistify_unreadable_backend_not_checked, :logistify_unreadable_backend,
           "The search backend can't be reached. The card says Not checked and records no successful check."}
        ] do
      scenario = ScrypathFixtures.Scenarios.get!(scenario_id, now)
      summary = posture(scenario, now)

      %Variation{
        id: id,
        description: description,
        attributes: %{
          row: hd(summary.rows),
          summary: summary,
          mount_path: "/ops",
          now: now
        }
      }
    end
  end

  # The same three-way input `Posture.summary/4` hands to `Posture.build/3`, with the scan replaced
  # by direct `Posture.observe/2` calls (one allowlisted schema per scenario, so no sort).
  defp posture(scenario, now) do
    input =
      for mod <- scenario.allowlist,
          do:
            {mod,
             Posture.observe(
               mod,
               ScrypathOps.Catalog.DiagnosisFixture.options(scenario.scrypath_opts)
             )}

    Posture.build(input, now, nil)
  end
end
