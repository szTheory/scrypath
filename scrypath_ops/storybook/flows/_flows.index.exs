defmodule ScrypathOps.Catalog.Indexes.Flows do
  # Tier 5 of 5 (primitives, patterns, areas, screens, flows): one screen state in one persona's job
  # situation, such as the on-call engineer holding a retry receipt. Each variation names, in its
  # story's `provenance/0`, the mounted test that proves what its description claims. The
  # cross-screen walk itself is the journey test, not a story.
  use PhoenixStorybook.Index

  def folder_name, do: "Flows"
  def folder_open?, do: true
  def folder_index, do: 4

  # The file name keeps the job id (the contract test requires it); the sidebar shows plain words.
  def entry("job_03_on_call_recovers_failed_sync"),
    do: [name: "On-call engineer recovers a failed sync"]
end
