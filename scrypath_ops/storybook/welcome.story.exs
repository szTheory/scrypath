defmodule ScrypathOps.Catalog.Stories.Welcome do
  # The first page of the storybook (`/storybook` opens on the first story, and story entries sort
  # before folders). It says where the catalog comes from and what the screens are, in the words a
  # reviewer needs before looking at a story. A page story renders in the storybook's own frame, not in
  # an iframe, so it uses plain markup and the product's text classes only.
  #
  # `mix scrypath_ops.catalog.serve` stores the build facts before it starts the endpoint; this page
  # reads them at render time. They are the facts of the moment the server started: the pages follow
  # the working tree (`ScrypathOps.Catalog.Reload`), the facts do not. The status line under them
  # (`ScrypathOps.Catalog.Freshness`) says whether a restart is needed. Without them (a test, or an
  # endpoint started another way) every git value reads "unknown", never a guess. The `data-catalog-*` attributes are the stable markers a
  # script reads from the dead render (`npm run ui:preflight` and the serve task's port check).
  #
  # The page claims no design is approved. Keep it that way: approval is the maintainer's to give.
  use PhoenixStorybook.Story, :page

  @build_info_key {ScrypathOps.Catalog, :build_info}

  @layout """
  #catalog-start-here { font-family: var(--font-sans); max-width: 48rem; padding: 1.5rem; display: grid; gap: 2rem; }
  #catalog-start-here section { display: grid; gap: 0.75rem; }
  #catalog-start-here h1, #catalog-start-here h2, #catalog-start-here p, #catalog-start-here ul, #catalog-start-here ol, #catalog-start-here dl { margin: 0; }
  #catalog-start-here ul, #catalog-start-here ol { display: grid; gap: 0.5rem; padding-left: 1.25rem; }
  #catalog-start-here ul { list-style: disc; }
  #catalog-start-here ol { list-style: decimal; }
  #catalog-start-here dd { overflow-wrap: anywhere; }
  """

  def doc, do: "How to read this storybook."

  def render(assigns) do
    assigns =
      Phoenix.Component.assign(assigns,
        info: info(),
        freshness: ScrypathOps.Catalog.Freshness.check(),
        layout: @layout
      )

    ~H"""
    <style phx-no-curly-interpolation>
      <%= @layout %>
    </style>
    <div id="catalog-start-here">
      <p class="text-ops-body">
        This storybook shows the screens of ScrypathOps, the operator app for Scrypath. Each story is drawn by the same code as the real app. Open one story at a time and check it in light and dark.
      </p>

      <section aria-labelledby="catalog-source">
        <h2 id="catalog-source" class="text-ops-h2">Where this storybook comes from</h2>
        <p class="text-ops-body">
          These facts were taken when this storybook started. Pages follow your files, so a refresh shows your latest edits.
        </p>
        <p class="text-ops-body" id="catalog-freshness" data-catalog-freshness={@freshness.state}>
          <strong>{freshness_label(@freshness.state)}</strong> {freshness_detail(@freshness.state)}
        </p>
        <dl class="ops-facts">
          <div>
            <dt>Main branch</dt>
            <dd data-catalog-main-sha={@info.main_sha}>main@{@info.main_sha}</dd>
          </div>
          <div>
            <dt>Code at start</dt>
            <dd data-catalog-head-sha={@info.head_sha}>{@info.head_sha}</dd>
          </div>
          <div>
            <dt>Uncommitted changes at start</dt>
            <dd data-catalog-dirty={@info.dirty}>{dirty_label(@info.dirty)}</dd>
          </div>
          <div>
            <dt>Checkout</dt>
            <dd data-catalog-checkout={@info.checkout}>{@info.checkout}</dd>
          </div>
          <div>
            <dt>Clock in every story</dt>
            <dd data-catalog-epoch={@info.epoch}>{@info.epoch}</dd>
          </div>
        </dl>
      </section>

      <section aria-labelledby="catalog-what">
        <h2 id="catalog-what" class="text-ops-h2">What you are looking at</h2>
        <ul class="text-ops-body">
          <li>Each story is the real component, not a mock-up.</li>
          <li>
            The data is made up. Shopadelic, Wikily and Logistify are invented shops.
          </li>
          <li>
            Nothing is live. Buttons and links do nothing here.
          </li>
          <li>The clock is frozen at 2026-11-20 14:00 UTC, so a story looks the same every time.</li>
        </ul>
      </section>

      <section aria-labelledby="catalog-tiers">
        <h2 id="catalog-tiers" class="text-ops-h2">How the stories are grouped</h2>
        <p class="text-ops-body">
          The sidebar reads from the whole job down to the smallest piece, and the Reference pages
          come first. Here are the levels, smallest first.
        </p>
        <ol class="text-ops-body">
          <li><strong>Primitives</strong>: one small piece, such as a button.</li>
          <li>
            <strong>Patterns</strong>: a few pieces that work together, such as a set of filters.
          </li>
          <li><strong>Areas</strong>: one part of a screen, such as a failed row.</li>
          <li>
            <strong>Screens</strong>: a whole page, with the app's navigation and the preferences beside it.
          </li>
          <li>
            <strong>Flows</strong>: one screen at one moment in a task, such as an engineer retrying failed work.
          </li>
        </ol>
      </section>

      <section aria-labelledby="catalog-persona">
        <h2 id="catalog-persona" class="text-ops-h2">Who the stories follow</h2>
        <p class="text-ops-body">
          One person so far: the on-call engineer. They were paged because search looks unhealthy or sync work failed. They need to find what is affected and take a safe step to recover.
        </p>
      </section>

      <section aria-labelledby="catalog-behavior">
        <h2 id="catalog-behavior" class="text-ops-h2">What a story can't show</h2>
        <p class="text-ops-body">
          A story is one moment on a screen, so nothing responds to clicks. To see how a screen behaves, use the running ScrypathOps preview.
        </p>
      </section>

      <section aria-labelledby="catalog-frame">
        <h2 id="catalog-frame" class="text-ops-h2">The frame around the stories</h2>
        <p class="text-ops-body">
          The sidebar, toolbar and theme switch come from the Phoenix Storybook library, not from the ScrypathOps app. Judge only what is inside the story.
        </p>
      </section>

      <section aria-labelledby="catalog-status">
        <h2 id="catalog-status" class="text-ops-h2">Review status</h2>
        <p class="text-ops-body">
          Nothing here is an approved design. These are today's screens, shown so you can review them.
        </p>
      </section>
    </div>
    """
  end

  defp info do
    stored = :persistent_term.get(@build_info_key, %{})

    Map.merge(
      %{
        main_sha: "unknown",
        head_sha: "unknown",
        dirty: "unknown",
        checkout: "unknown",
        epoch: DateTime.to_iso8601(ScrypathFixtures.preview_epoch())
      },
      stored
    )
  end

  defp freshness_label(:current), do: "Up to date."
  defp freshness_label(:moved), do: "Up to date."
  defp freshness_label(:restart), do: "Out of date."
  defp freshness_label(:unknown), do: "Not checked."

  defp freshness_detail(:current), do: "A refresh shows your latest edits."

  defp freshness_detail(:moved),
    do:
      "The checkout has moved to a newer commit since this storybook started. Pages show its current files."

  defp freshness_detail(:restart),
    do: "Settings or libraries changed after this storybook started. Stop it and start it again."

  defp freshness_detail(:unknown),
    do: "This storybook was not started the usual way, so it cannot tell."

  defp dirty_label("true"), do: "Yes"
  defp dirty_label("false"), do: "No"
  defp dirty_label(_unknown), do: "Unknown"
end
