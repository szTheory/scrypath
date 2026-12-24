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
  #
  # The steps are short goal names. Each variation's note is written from the operator's point of
  # view: what they are trying to accomplish, where they look, what they do and what they observe.
  # Never describe what a screen contains or links to; that is UI anatomy, not the job.
  @doc "Builds the flow summary and its ordered steps as the storybook's header HTML."
  defmacro header(summary, steps) do
    html = build(summary, steps)
    quote do: unquote(html)
  end

  defp build(summary, steps) when is_binary(summary) and is_list(steps) and steps != [] do
    items =
      Enum.map_join(steps, "\n", fn
        {name, anchor} ->
          "<li><a href=\"##{escape(anchor)}\">#{escape(name)}</a></li>"

        name when is_binary(name) ->
          "<li>#{escape(name)}</li>"
      end)

    "#{escape(summary)}\n<div class=\"psb-doc\"><ul>\n#{items}\n</ul></div>"
  end

  defp escape(text) do
    text |> Phoenix.HTML.html_escape() |> Phoenix.HTML.safe_to_string()
  end
end
