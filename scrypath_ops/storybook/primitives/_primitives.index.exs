defmodule ScrypathOps.Catalog.Indexes.Primitives do
  # The tiers follow the glossary ladder: primitives, patterns, areas, screens, flows. The index
  # numbers keep the sidebar in that order instead of alphabetical.
  use PhoenixStorybook.Index

  def folder_name, do: "Primitives"
  def folder_open?, do: true
  def folder_index, do: 0

  # Sidebar names in plain words; the file name is the key.
  def entry("ops_badge"), do: [name: "Badge"]
  def entry("ops_button"), do: [name: "Button"]
  def entry("ops_empty_state"), do: [name: "Empty state"]
  def entry("ops_panel"), do: [name: "Panel"]
  def entry("ops_sync_status"), do: [name: "Sync status"]
end
