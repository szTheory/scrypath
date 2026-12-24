defmodule ScrypathOps.Catalog.ReferenceLayout do
  @moduledoc false

  # One scoped stylesheet for the catalog's two reference pages (Domain language and User flows).
  # A page story renders inside the storybook shell, not in an iframe and not inside the app's
  # `.ops-shell`, so it carries its own layout built from the product's tokens and type faces. Keep
  # it plain CSS in a <style> tag, the same way the welcome page does.

  @css """
  .catalog-reference {
    font-family: var(--font-sans);
    color: var(--color-base-content);
    max-width: 62rem;
    padding: 1.5rem;
    display: grid;
    gap: 2rem;
  }
  .catalog-reference__lead {
    max-width: 64ch;
    line-height: var(--leading-ops-body);
    color: var(--ops-text-muted);
  }
  .catalog-reference__lead p + p { margin-top: 0.75rem; }
  .catalog-reference__index {
    display: flex;
    flex-wrap: wrap;
    gap: 0.5rem 1.5rem;
    font-size: var(--text-ops-sm);
    padding-bottom: 0.5rem;
  }
  .catalog-reference__index a {
    color: var(--color-primary);
    text-decoration-line: underline;
    text-decoration-thickness: 1px;
    text-underline-offset: 0.2em;
  }
  .catalog-reference__index a:hover { text-decoration-thickness: 2px; }
  .catalog-reference section {
    display: grid;
    gap: 0.75rem;
    padding-block: 1.5rem;
    border-top: 1px solid var(--color-base-300);
    scroll-margin-top: 1rem;
  }
  .catalog-reference h2 {
    font-size: var(--text-ops-h2);
    font-weight: 600;
    line-height: var(--leading-ops-tight);
  }
  .catalog-reference p,
  .catalog-reference li {
    line-height: var(--leading-ops-body);
    color: var(--ops-text-muted);
  }
  .catalog-reference ul {
    display: grid;
    gap: 0.375rem;
    padding-left: 1.25rem;
    list-style: disc;
  }
  .catalog-reference__terms { display: grid; gap: 1.25rem; }
  .catalog-reference__term {
    font-weight: 600;
    margin: 0 0 0.25rem;
    color: var(--color-base-content);
  }
  .catalog-reference__definition { margin: 0; }
  .catalog-reference__definition p + p,
  .catalog-reference__definition p + ul { margin-top: 0.5rem; }
  .catalog-reference__avoid {
    margin-top: 0.5rem;
    font-size: var(--text-ops-sm);
  }
  .catalog-reference__avoid strong { color: var(--color-base-content); font-weight: 600; }
  @media (min-width: 64rem) {
    .catalog-reference__terms > div {
      display: grid;
      grid-template-columns: 14rem minmax(0, 1fr);
      gap: 1.5rem;
      align-items: baseline;
    }
    .catalog-reference__term { margin: 0; }
  }
  .catalog-reference__roles { display: grid; gap: 1.25rem; }
  .catalog-reference__role {
    display: grid;
    gap: 0.25rem;
    padding-block: 0.25rem;
  }
  .catalog-reference__role dt { font-weight: 600; color: var(--color-base-content); }
  .catalog-reference__role dd { margin: 0; line-height: var(--leading-ops-body); color: var(--ops-text-muted); }
  .catalog-reference__jobs { display: grid; gap: 1rem; }
  .catalog-reference__job {
    display: grid;
    gap: 0.75rem;
    padding: 1rem 1.25rem;
    border: 1px solid var(--color-base-300);
    border-radius: var(--radius-ops-surface);
    background: var(--ops-surface-1);
  }
  .catalog-reference__job-when {
    font-size: var(--text-ops-md);
    font-weight: 600;
    color: var(--color-base-content);
    line-height: var(--leading-ops-tight);
  }
  .catalog-reference__job-facts {
    display: grid;
    gap: 0.5rem;
    margin: 0;
  }
  .catalog-reference__job-facts dt {
    font-size: var(--text-ops-sm);
    font-weight: 600;
    color: var(--ops-text-muted);
  }
  .catalog-reference__job-facts dd { margin: 0.125rem 0 0; line-height: var(--leading-ops-body); }
  .catalog-reference__flows { display: grid; gap: 0.5rem; padding-left: 0; list-style: none; }
  .catalog-reference__flows a {
    color: var(--color-primary);
    text-decoration-line: underline;
    text-decoration-thickness: 1px;
    text-underline-offset: 0.2em;
  }
  .catalog-reference__note {
    font-size: var(--text-ops-sm);
    color: var(--ops-text-muted);
  }
  """

  @doc "The scoped stylesheet for a reference page."
  def css, do: @css
end
