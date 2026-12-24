defmodule ScrypathOps.Catalog.Indexes.Patterns do
  # Tier 4 of 5, top down (flows, screens, areas, patterns, primitives): small groups of primitives
  # that more than one area or screen reuses, such as a filter group or a receipt. The index numbers
  # keep the sidebar in top-down order instead of alphabetical.
  use PhoenixStorybook.Index

  def folder_name, do: "Patterns"
  def folder_open?, do: true
  def folder_index, do: 4

  # Sidebar names in plain words; the file name is the key.
  def entry("delete_confirmation"), do: [name: "Delete confirmation"]
  def entry("failed_filters"), do: [name: "Failed sync filters"]
  def entry("retry_receipt"), do: [name: "Retry receipt"]
end
