defmodule ScrypathOps.Catalog.Indexes.Screens do
  # Tier 2 of 5, top down (flows, screens, areas, patterns, primitives): one whole page inside the
  # operator shell, such as Search health or Failed sync.
  use PhoenixStorybook.Index

  def folder_name, do: "Screens"
  def folder_open?, do: true
  def folder_index, do: 2

  # Sidebar names in plain words; the file name is the key.
  def entry("failed_sync"), do: [name: "Failed sync"]
  def entry("search_health"), do: [name: "Search health"]
end
