defmodule ScrypathOps.Catalog.Stories.DomainLanguage do
  # The root `GLOSSARY.md`, rendered as one reference page: the words the operator screens use, then
  # the words they avoid. The page reads the glossary at render time, so an edit shows on the next
  # refresh and there is no second copy to drift. A page story renders in the storybook's own frame,
  # not in an iframe, and not inside the app's `.ops-shell`, so it carries its own layout
  # (`ScrypathOps.Catalog.ReferenceLayout`).
  use PhoenixStorybook.Story, :page
  use Phoenix.Component

  alias ScrypathOps.Catalog.Glossary
  alias ScrypathOps.Catalog.ReferenceLayout

  def doc, do: "The words the operator screens use, and the words they avoid."

  def render(assigns) do
    assigns =
      Phoenix.Component.assign(assigns,
        glossary: Glossary.load(),
        css: ReferenceLayout.css()
      )

    ~H"""
    <style phx-no-curly-interpolation>
      <%= Phoenix.HTML.raw(@css) %>
    </style>
    <div id="catalog-domain-language" class="catalog-reference">
      <p class="catalog-reference__lead">
        The glossary is the single source for UI copy, docs and the copy lint. This page renders it
        as it stands, so the list here is the list the screens follow.
      </p>

      <%= case @glossary do %>
        <% {:ok, glossary} -> %>
          <div class="catalog-reference__lead">
            <.md_block :for={block <- glossary.lead} block={block} />
          </div>

          <nav class="catalog-reference__index" aria-label="Glossary sections">
            <a :for={section <- glossary.sections} href={"#catalog-#{slug(section.title)}"}>
              {section.title}
            </a>
          </nav>

          <section
            :for={section <- glossary.sections}
            id={"catalog-#{slug(section.title)}"}
            aria-labelledby={"catalog-#{slug(section.title)}-title"}
          >
            <h2 id={"catalog-#{slug(section.title)}-title"}>{section.title}</h2>
            <.md_block :for={block <- section.blocks} block={block} />
            <dl :if={section.entries != []} class="catalog-reference__terms">
              <div :for={entry <- section.entries}>
                <dt class="catalog-reference__term"><.md text={entry.term} /></dt>
                <dd class="catalog-reference__definition">
                  <.md_block :for={block <- entry.blocks} block={block} />
                  <p :if={entry.avoid} class="catalog-reference__avoid">
                    <strong>Avoid</strong> {entry.avoid}
                  </p>
                </dd>
              </div>
            </dl>
          </section>
        <% {:error, :missing} -> %>
          <p class="catalog-reference__lead">
            The glossary file is not on this checkout, so there is nothing to show. The page reads
            <code class="ops-inline-code">GLOSSARY.md</code>
            at the repository root.
          </p>
      <% end %>
    </div>
    """
  end

  defp md_block(%{block: {:p, text}} = assigns) do
    assigns = Phoenix.Component.assign(assigns, :text, text)

    ~H"""
    <p><.md text={@text} /></p>
    """
  end

  defp md_block(%{block: {:ul, items}} = assigns) do
    assigns = Phoenix.Component.assign(assigns, :items, items)

    ~H"""
    <ul>
      <li :for={item <- @items}><.md text={item} /></li>
    </ul>
    """
  end

  # `**bold**` and `` `code` `` in glossary prose, rendered as markup rather than literal markers.
  defp md(assigns) do
    assigns = Phoenix.Component.assign(assigns, :parts, inline_parts(assigns.text))

    ~H"""
    <%= for {kind, part} <- @parts do %>
      <%= case kind do %>
        <% :strong -> %>
          <strong>{part}</strong>
        <% :code -> %>
          <code class="ops-inline-code">{part}</code>
        <% :text -> %>
          {part}
      <% end %>
    <% end %>
    """
  end

  @inline ~r/\*\*(.+?)\*\*|`([^`]+)`/

  defp inline_parts(text) do
    @inline
    |> Regex.split(text, include_captures: true, trim: true)
    |> Enum.map(fn part ->
      case Regex.run(~r/^\*\*(.+)\*\*$/, part) do
        [_, inner] ->
          {:strong, inner}

        nil ->
          case Regex.run(~r/^`(.+)`$/, part) do
            [_, inner] -> {:code, inner}
            nil -> {:text, part}
          end
      end
    end)
  end

  defp slug(title) do
    title
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9]+/, "-")
    |> String.trim("-")
  end
end
