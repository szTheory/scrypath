defmodule ScrypathOps.Catalog.Indexes.Areas do
  # Tier 3 of 5 (primitives, patterns, areas, screens, flows): one part of a page, built from
  # patterns and primitives, such as a verdict or one failed row.
  use PhoenixStorybook.Index

  def folder_name, do: "Areas"
  def folder_open?, do: true
  def folder_index, do: 2

  # Sidebar names in plain words; the file name is the key.
  def entry("document_freshness"), do: [name: "Document freshness"]
  def entry("failed_row"), do: [name: "Failed row"]
  def entry("failed_summary"), do: [name: "Failed sync summary"]
  def entry("health_schema_row"), do: [name: "Schema card"]
  def entry("health_verdict"), do: [name: "Health verdict"]
  def entry("recovery_status"), do: [name: "Retry status"]
end
