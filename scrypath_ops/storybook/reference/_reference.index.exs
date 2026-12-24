defmodule ScrypathOps.Catalog.Indexes.Reference do
  # The reference pages, kept above the tiers: the domain language the screens use and the jobs they
  # serve. They read the glossary and the experience model at render time, so they stay current
  # without a second copy. The folder sits at the top of the sidebar; "Start here" stays the landing
  # page because the storybook opens its first story, and a folder never precedes one.
  use PhoenixStorybook.Index

  def folder_name, do: "Reference"
  def folder_open?, do: true
  def folder_index, do: 0

  def entry("domain_language"), do: [name: "Domain language"]
  def entry("user_flows"), do: [name: "User flows"]
end
