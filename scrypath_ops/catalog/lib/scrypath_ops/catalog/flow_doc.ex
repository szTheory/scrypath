defmodule ScrypathOps.Catalog.FlowDoc do
  @moduledoc false

  # A flow story's page header: one summary paragraph, then the walk's steps as the storybook's own
  # list. The storybook renders a component function's `@doc` as the page header up to the first
  # blank line and collapses the rest behind "Read more", so the list follows the summary with no
  # blank line between them. `psb-doc` is the storybook's doc list style; do not use ScrypathOps
  # components here, or the catalog shell would carry the product's styling.
  #
  # The doc must live on a function in a compiled module: a story `.exs` is compiled in memory, and
  # `Code.fetch_docs/1` cannot read it back, so a wrapper defined in the story would render no doc.
  # Flow wrappers live in `ScrypathOps.Catalog.FlowScreens`.
  @doc "Builds the flow summary and its ordered steps as the storybook's header HTML."
  defmacro header(summary, steps) do
    html = build(summary, steps)
    quote do: unquote(html)
  end

  defp build(summary, steps) when is_binary(summary) and is_list(steps) and steps != [] do
    items = Enum.map_join(steps, "\n", &"<li>#{escape(&1)}</li>")

    "#{escape(summary)}\n<div class=\"psb-doc\"><ul>\n#{items}\n</ul></div>"
  end

  defp escape(text) do
    text |> Phoenix.HTML.html_escape() |> Phoenix.HTML.safe_to_string()
  end
end
