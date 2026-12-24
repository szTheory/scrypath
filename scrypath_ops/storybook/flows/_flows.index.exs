defmodule ScrypathOps.Catalog.Indexes.Flows do
  # Tier 1 of 5, top down (flows, screens, areas, patterns, primitives): one screen state in one
  # persona's job situation, such as the on-call engineer holding a retry receipt. The sidebar reads
  # from the whole job down to the smallest piece. Each variation names, in its story's
  # `provenance/0`, the mounted test that proves what its description claims. The cross-screen walk
  # itself is the journey test, not a story.
  use PhoenixStorybook.Index

  def folder_name, do: "Flows"
  def folder_open?, do: true
  def folder_index, do: 1

  # The file name keeps the job id (the contract test requires it); the sidebar shows plain words.
  def entry("job_03_on_call_recovers_failed_sync"),
    do: [name: "On-call engineer recovers a failed sync"]
end
