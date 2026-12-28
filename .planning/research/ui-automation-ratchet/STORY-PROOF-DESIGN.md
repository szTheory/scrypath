# Story-proof design — delegated research note (2026-12-28)

Researcher's output, lightly condensed. Question: in this stack, what is the best mechanism for a "story that can fail" — a storybook entry that asserts user-visible behaviour, not just that a component renders?

## What already exists (the baseline)

- Stories are static server renders over fixtures; buttons do nothing (`scrypath_ops/storybook/screens/failed_sync.story.exs:2-4`).
- Every variation is rendered once through the real iframe route in light and dark in `setup_all`, and the same pass feeds render-all, identical-variation, DOM-hygiene and copy checks (`catalog_contract_test.exs:123-125,1387-1404`).
- A story declares a "proof": `provenance/0` returns `render only`, `Mounted <test path>`, or `Mounted <test path> · Claim: <text>` (`catalog/lib/scrypath_ops/catalog/provenance.ex:1-30`). The contract verifies the named file exists and **contains the scenario id string** (`catalog_checks.ex:270-295`; `catalog_contract_test.exs:255-284`). This is the only current link between a story and a test, and it is a string match, not a behaviour assertion.
- Mounted LiveView tests already exist and are keyed by the same scenario: `posture_live_test.exs` mounts `/ops/health` under `FixtureEnv.put(scenario)` and canonicalises the mounted row/verdict/page against the same component functions the stories render (`posture_live_test.exs:1350-1475`); `catalog_journey_test.exs` is the JOB-03 interaction journey (`:81-245`).
- The fixture scenario is the shared seam and carries an independent oracle: `ScrypathFixtures.Scenario` has `expect: %{sync_status:, failed_sync_work:, index_contract_drift:, posture: %{state:, headline:}}` (`fixtures/scrypath_fixtures/lib/scrypath_fixtures/scenario.ex:14-20`; e.g. `shopadelic.ex:125-135`), and `fixtures_round_trip_test.exs` drives the real library through it. Stories already name the scenario id in their variation tuples (`health_schema_row.story.exs:38-56`, `health_verdict.story.exs:34-47`, `search_health.story.exs:32-39`).
- There is no per-story behaviour assertion hook. `%Variation{}` has no assertion field, and `render only` is accepted for any tier. That is the gap.

## Candidates

**(a) Story = server render + HTML/selector assertions in ExUnit.** The story exposes a pure `assertions/0` map; the contract test evaluates it against the HTML it already rendered.

- Pros: zero new render cost; no browser; no new lane; fails in the required `ops-ui` job; matches the repo's pure-check-plus-planted-input style.
- Cons: proves only that the component renders a view-model the story built; does not exercise mount, events, redirects, async or authorization; assertions are easy to make tautological; does not prove the app produces that view-model.

**(b) Story declares a scenario; a LiveViewTest mounts the real LiveView with the same scenario.**

- Pros: proves the real mount, async loads, events, redirects and auth gating server-side; catches story/app drift; no browser; the scenario `expect` map is an independent oracle; the repo already does exactly this.
- Cons: each case pays a mount; needs env stubs; `async: false` because the scenario writes global app env; story and test can still drift because today the proof link is only the scenario-id string; a test can build its own fixture data and prove less than the story shows.

**(c) Story URL driven by Playwright in the mounted preview.**

- Pros: the only mechanism that sees CSS, theme cascade, `phx-hook` JS, focus, geometry and axe; the mounted preview proves the host-mount path; the fidelity probe already compares computed styles (non-gating).
- Cons: slowest and flakiest; needs Docker + a server; the story iframe has no interaction; the nightly e2e was already red and takes ≈12.6 min; belongs to advisory/nightly.

**(d) Hybrid: cheap structural/state assertions in ExUnit on every story + a bounded set of interaction assertions as LiveViewTest keyed by story id.** This is (a) + (b) with one shared assertion source, plus the existing canon-equality seam. Recommended.

## Recommendation and seam design

Adopt (d). Keep the story a static visual artifact, but make each non-primitive variation carry a machine-checked proof in two layers:

1. **Fidelity seam (already present, generalise it).** A `Mounted` story must have a test that canonicalises the story's component output against the real mounted LiveView output for the same scenario, as `posture_live_test.exs:1398-1475` does (`HtmlCanon.canon(mounted) == HtmlCanon.canon(component)`, with a control that a changed assign fails). Note the current canon test calls the component function, not the story's `variations/0`, so a story that passes a wrong assign can still pass it — layer 2 closes that.
2. **Behaviour seam (new).** One assertion list per variation, evaluated twice: against the static story render (layer a) and against the mounted page under the same scenario (layer b).

The shared seam — one pure function, two consumers, one fixture:

```elixir
# scrypath_ops/catalog/lib/scrypath_ops/catalog/proof.ex  (pure, no app started)
def for_variation("/screens/failed_sync", :shopadelic_failed_journey) do
  %{
    scenario: :shopadelic_failed_journey,
    # expected values come from the scenario's own :expect, not from the story builder
    assertions: [
      {:text, "#failed-sync-summary-heading", & &1.expect.posture.headline},
      {:has, "button[data-testid='failed-sync-retry'][phx-value-id='101']"},
      {:has, "[data-sync-status='failed']"}
    ]
  }
end
```

- The story's `variations/0` already builds from `Scenarios.get!(scenario_id, now)`; the proof module names the same `scenario_id`.
- The contract test evaluates `assertions` against the rendered story HTML (free, existing pass).
- A `*_live_test` does `FixtureEnv.put(Scenarios.get!(scenario_id, now))`, mounts the real route, `render_async/1`, and evaluates the **same** list against the mounted HTML via the same `CatalogChecks.assertion_problems/2`.
- The expected value is read from `scenario.expect` (an independent declaration), so the assertion cannot be satisfied by the story's builder inventing a value. If the builder changes the state, the scenario `expect` and the assertion fail together.

**Why they cannot drift:** the join key is the scenario id (already the join key in `CatalogChecks.scenario_prefix/2`, `catalog_checks.ex:291-295`), and the assertion list is a single function. There is no second copy of the expected text.

**Making a missing assertion fail CI:**

- Extend `CatalogChecks` with `assertion_problems/2` and a `no_assertion` rule: every non-primitive variation (`tier in [:area, :screen, :flow, :pattern]`) must have a non-empty assertion list; missing or empty is `{:no_assertion, variation_id}` and fails the contract test, which already gates merges.
- Tighten `provenance_problems`: `render only` is rejected for `:area | :screen | :flow` unless the variation has a recorded reason. A `Mounted` proof must name the scenario id **and** at least one key the test asserts from `scenario.expect`. Today the check only greps the scenario id.
- Require a `@tag story:` / `@tag scenario:` on the mounted test and have the contract test verify the tag, so a proof cannot point at a test that merely mentions the scenario in a comment.

**Keeping it cheap:** structural assertions add milliseconds to the existing `setup_all` render pass (≈50 variations × 2 themes ≈ 100 mounts, already paid). Behaviour tests are a bounded set — one per screen-tier and flow-tier story, optionally one per area — in the same `mix test` run. No browser in required CI.

## Detecting a story that proves nothing

- **Renders but asserts nothing:** `assertions/0` absent/empty for a non-primitive variation → `{:no_assertion, id}`.
- **Asserts on a fixture it configured itself:** require at least one assertion per screen/flow/area variation whose expected value is `&scenario.expect...` (not a value returned by the story's own `variations/0`). A check can compare the assertion's expected value against the story's computed view-model and flag exact matches as `{:tautological, id}`. The stronger, already-in-house method is a mutation test: render the variation, mutate one field of the view-model, require the assertion to fail — the same planted-cause pattern used throughout `catalog_contract_test.exs:438-777`.
- **Asserts text that is always present:** cross-variation discrimination. For each assertion, at least one sibling variation of the same story must fail it. An assertion that passes on every variation is `{:non_discriminating, id, assertion}`.
- **Mounted proof that asserts nothing:** the shared-assertion design makes this structurally impossible; for belt-and-braces, the contract verifies the test file names the scenario id and an `expect` key, and has the `@tag story:` for the path.
- **State coverage gap:** every `expect.posture.state` reachable in the registry should be shown by at least one story variation and asserted by at least one mounted test, so a state cannot exist with no story and no proof.

## Cost and lane

| Approach | Marginal cost | Lane |
|---|---|---|
| (a) ExUnit render + assertions | ~0 extra renders; assertions add ms. The whole `ops-ui` job median is ≈410 s (ADR 0001, measured), of which the render pass is a small slice. | `ops-ui` required |
| (b) LiveViewTest behaviour | ~0.2–1 s per simple mount; the multi-mount journey is heavier. A bounded set of 6–10 tests adds a few seconds. | `ops-ui` required |
| (c) Playwright | full `ecommerce-e2e` ≈12.6 min; catalog tier-S estimate ≈2 min on one runner. | advisory/nightly |
| (d) Hybrid | (a) + a bounded (b); no browser. | `ops-ui` required; Playwright stays advisory |

`verify.ops_ui` runs `mix test` in `scrypath_ops` with isolated build/deps dirs, so anything under `scrypath_ops/test` is already required.

## LiveView-specific failure modes and honest exclusion

- **Async assigns.** `start_async` is used in `sync_drift_live.ex:326,671,1157,1182,1346`; the journey calls `render_async/1` before asserting. Rule: a mounted behaviour test must `render_async/1` before asserting; without it you assert the loading state. A static story bypasses async because its builder is pure, so a story cannot show a loading state unless a variation is built for it.
- **`phx-hook` behaviour is invisible server-side.** Hooks: `OpsModal`, `OpsToast`, `OpsTimestampCopy`, `OpsNavDrawer`, `CommandPalette`, `OpsRefreshButton`, `OpsFieldValidation`, `OpsSearchDraft`, `OpsHelpAnchor` (`scrypath_ops/assets/js/app.js:102`, `storybook.js:84`). Server HTML carries only the hook attribute. Cover by (i) attribute pins in ExUnit (`modal_focus_contract_test.exs:9-24` pins `data-ops-modal-initial-focus`); (ii) browser assertions in `operator.spec.ts`; (iii) honest exclusion: a hook-only behaviour gets `render only` with a recorded reason or a `Mounted` test that asserts the attribute the hook reads, never a claim that the hook effect is proven.
- **JS commands.** 21 `JS.*` uses (e.g. `search_live.ex:1344-1346,2016-2017`; `ops_ui.ex:1543-1544`; `core_components.ex:51`; `layouts.ex:394-406,436-462`). `LiveViewTest` does not execute the client command chain; `JS.push` dispatches the server event, but `JS.toggle/hide/show/dispatch/set_attribute` have no server-side effect. Cover the server half in LiveViewTest and assert the attribute the command reads; cover the DOM half in Playwright.
- **Focus management.** Focus is client state; server HTML carries `autofocus`/`phx-mounted`/`data-ops-modal-initial-focus` but not focus. Never claim a server test proves focus; pin the attribute and assert actual focus only in the browser lane.
- **Streams.** `phx-update="stream"` renders server-side; a CSS-only empty state is not observable server-side. Assert the stream items, not the CSS empty state.
- **Redirects.** `follow_redirect/2` handles server redirects (`catalog_journey_test.exs:131,202,238`); client `push_navigate` is server-initiated and testable, but a pure client navigation is not.
- **Theme.** The story pass renders both themes explicitly; `LiveViewTest` renders one. Assert theme-independent structure in the mounted test and leave theme contrast to the token/contrast checks and the browser lane.
- **Async ordering.** Use `:sys.get_state` barriers, not sleeps (`catalog_journey_test.exs:466`).

## Confidence

- Mechanisms, file locations and existing seams: high (read directly).
- Recommendation (d): high for this repo, because (a) and (b) already exist and (c) is explicitly advisory.
- Cost figures: medium — the ≈410 s `ops-ui` median and ≈12.6 min e2e are measured in-repo; per-mount and assertion marginal costs are estimates.
- LiveViewTest semantics (no JS/focus execution, `render_async` waits on async assigns): high from Phoenix docs; no doc line fetched in this pass.
- The mutation and cross-variation discrimination checks are proposed, not implemented; medium that they are cheap enough without tuning.

## One-line outcome

Build the proof as a shared `assertions/0` (or `Catalog.Proof` module) keyed by scenario id, evaluated against both the static story render and a mounted `LiveViewTest` for the same scenario; keep the existing canon-equality seam as the fidelity check; reject `render only` and empty assertions for area/screen/flow tiers; keep Playwright advisory.
