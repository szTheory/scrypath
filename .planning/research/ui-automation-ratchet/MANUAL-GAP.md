# Manual-to-repo gap inventory — delegated research note (2026-12-28)

Researcher's output, lightly condensed. Read-only inventory against the manual (`~/Documents/storybok-automation-process-ui-generic-prompt.txt`, cited as §N). Confidence high on file facts, medium on effort estimates. Paths repo-relative.

## Verdict in one paragraph

The repo has built the **language and fixture half** of the manual unusually well: an executable glossary/copy-rule system, raw-wire fixture builders with closed enums, a frozen clock, deterministic fixtures, a storybook contract that renders every variation in both themes, and story/real-screen seam equality for every story that exists. It has **not** built the **coverage and feedback half**: only 2 of 6 screens have screen stories, 48 of 53 `OpsUi` components have no story, there is no loading or phone state, no story-level assertion, no axe on stories, no standing visual baseline, and the one rendered-quality browser lane is advisory and nightly. Prior research already specified L1–L5; L1 is largely present, L2/L3/L5 are not built, L4's paid judge was correctly retired.

## Coverage matrix (condensed)

### §3 Language

| Mechanism | Verdict | Evidence | Cheapest close |
|---|---|---|---|
| JTBD files, one per job, with edge cases | Partial | Jobs table (`.planning/reference/OPERATOR-UI-QUALITY.md:35-41`, 5 jobs) parsed into a catalog page (`scrypath_ops/catalog/lib/scrypath_ops/catalog/jobs.ex:23-28,59-75`; `storybook/reference/user_flows.story.exs:56-90`). No per-job file, no edge-case list, no "not yet storied" status. | A job-doc test: each `JOB-*` has a flow story or an explicit reason. |
| Job tag on every story; bidirectional test | Absent | Stories carry `job/0` (`storybook/screens/failed_sync.story.exs:20`, all `JOB-03`), but no tags and one job. `Provenance` hardcodes `ROLE-OPS`/`JOB-03` (`catalog/lib/.../provenance.ex:12-13`). `coverage_problems/4` covers components and routes only (`test/support/catalog_checks.ex:133-155`). | Parse jobs from the quality doc; collect `story.job()` and flow paths; require each job to have a story or a reason. |
| Glossary with code-name differences and traps | Present | `GLOSSARY.md`; rendered live at `storybook/reference/domain_language.story.exs:20-60`; copy rows must cite a real term (`test/support/copy_rules.ex:222-225`); every "Status wording" term must be cited by a row (`:367-373`). | — |
| Every `_Avoid_` line executable | Partial | Only status-wording terms are enforced. `copy_rules.json:9-15` admits gaps: JS strings, non-rendered attribute text, non-English. | Parse all `_Avoid_:` lines, scan rendered copy, baseline hits, fail on gains. |
| VOICE.md pattern table | Absent | No `VOICE.md`; some rules in `DESIGN.md:54-70` and `OPERATOR-UI-QUALITY.md:72`; rows enforce specific phrases. | One page; convert 3–5 patterns into rows over registered surfaces. |
| LAYOUT.md naming one component per need + phone rules | Partial | `DESIGN.md:19-33`, `assets/css/DESIGN-TOKENS.md`; `design_tokens_contract_test.exs:138-150` requires every `OpsUi` export in the token catalog. No layout page, no small-screen component rules. | Short layout page; assert the named shared components exist and are the only ones used. |

### §4 Organise

| Mechanism | Verdict | Evidence |
|---|---|---|
| Five tiers + docs | Present | `storybook/{primitives,patterns,areas,screens,flows,reference}`; tier classifier `catalog_checks.ex:69-80`. |
| Situation names + one-sentence description | Present | Description required, ≤140 chars (`catalog_checks.ex:158,228-238`). |
| Most effort on Sections/Pages | Absent | 16 component stories: 5 primitives, 3 patterns, 6 areas, 2 screens, 1 flow. 48/53 `OpsUi` components in `@no_story` (`catalog_contract_test.exs:51-99`); 4 of 6 routes deferred (`:112-119`). |
| Publish Storybook with each PR preview | Absent | Local server only (`catalog/lib/mix/tasks/scrypath_ops.catalog.serve.ex:1-40`); no per-PR artifact. |

### §5 Harness

| Mechanism | Verdict | Evidence |
|---|---|---|
| Mount the real app | Partial (strong for covered stories) | Stories render the same view-model functions the LiveViews render; seam tests compare story output with the mounted page canonically (`failed_sync_live_test.exs:1103-1160,1201-1285`; `posture_live_test.exs:1350-1400`; `sync_drift_live_test.exs:968-1106`). Not the LiveView process itself. |
| Network builders, fixtures shared with e2e | Present (equivalent) | Raw wire shapes, closed enums, recorded v1.15 payloads (`fixtures/scrypath_fixtures/lib/scrypath_fixtures/check.ex:1-60`). |
| Fail on anything unmocked | Absent/N/A | Static stories make no requests; mounted tests use permissive stubs that return `[]` rather than raising (`test/support/copy_stubs/posture.ex:20-60`). |
| Settle before checks | N/A | No play/async story. |
| Reset stores/session/handlers | Present | `FixtureEnv.put/1` saves/restores every app-env key and a clock file (`test/support/fixture_env.ex:27-64`); catalog endpoint proves no DB query (`catalog_endpoint_test.exs:18-47`). |
| Pin env: clock, timezone, viewports, animations | Partial | Clock frozen at 2026-11-20 14:00 UTC (`fixtures/scrypath_fixtures/lib/scrypath_fixtures.ex:13,22`); relative-time determinism tested. No story viewports: frame is laptop-only (`catalog/lib/.../frames.ex:13`). No timezone story; one e2e local-time test (`ui_baseline.spec.ts:57-80`). |
| Real extremes | Present | Hostile ids, 1,200-task history, deep queue (`fixtures/.../README.md:50-73`; `fixtures_hostile_render_test.exs:1-30`). |

### §6 Required states

| Mechanism | Verdict | Evidence |
|---|---|---|
| Loading/Failure/Empty/Phone per page, enforced | Absent (data partial) | Only two screen stories; Search health has degraded + unconfigured, Failed sync has failed + missing backend. No loading story anywhere; `ops_loading` unstoried (`catalog_contract_test.exs:70`). No phone frame. The repo's own rule asks for these states (`OPERATOR-UI-QUALITY.md:74`) but nothing enforces it. |
| Lists/forms/actions/delete/access/stale/keyboard | Partial | Many exist in LiveView tests and copy surfaces (33 mounted states, `test/support/copy_surfaces.ex:27-60`), not as stories. No denied-access story, stale-data story or long-translation story. |

### §7 Stories that can fail

| Mechanism | Verdict | Evidence |
|---|---|---|
| Story asserts what the user sees; actions assert the request | Absent in stories; present in mounted layers | `Variation` has no play/assert field (`scrypath_ops/deps/phoenix_storybook/lib/phoenix_storybook/stories/variation.ex:48`); behaviour is asserted in LiveView tests, the journey (`catalog_journey_test.exs:82-245,278-310`) and e2e. |
| Layout measured | Partial | Playwright geometry/overflow helpers (`e2e/helpers/operator-ui.ts:7-45`), required `operator.spec.ts`, advisory matrix specs. No story-level layout check. |
| Accessible names | Partial | DOM hygiene checks duplicate ids, dangling ARIA, unnamed `button/a/input/select/textarea` (`catalog_checks.ex:97-110,406-419`). Not `role=button`/`[tabindex]`. |
| "Not there" needs a partner | Partial | Journey uses positive controls (`catalog_journey_test.exs:324-356`); not a general rule. |
| Prove the story can fail | Present for contracts, absent per story | Many planted-failure tests (`catalog_contract_test.exs:438-954`, `copy_rules_contract_test.exs:69-698`). No requirement each story's own behaviour was broken and seen red; the provenance "Mounted" proof is a substring check (`catalog_checks.ex:272-288`). |
| Known-bug stories tagged failing today | Absent | F2 (unbounded backend error text) recorded only as a story comment (`storybook/areas/failed_row.story.exs:9-12`). |

### §10 Visual regression

Absent as a gate. No story screenshots. `admin_screenshot_matrix.spec.ts:1-45` captures only. `admin-light-baseline-check.mjs:39-70` checks file inventory/width, explicitly "not pixel parity" (`e2e/UI-REVIEW.md:48`). `light-pixel-diff.mjs` is a disposable Phase 130 tool against `.tmp`. Phase 185 has a manual exact before/after session, not a standing gate. `catalog-fidelity-probe.mjs:4-6` is explicitly non-gating.

### §11 Ratchets

| Ratchet | Verdict | Evidence |
|---|---|---|
| a. Every story asserts | Absent | Global render/hygiene/copy/provenance checks are not per-story assertions. |
| b. Every page has loading/failure/empty/phone | Absent | See §6. |
| c. Accessibility violations fail the story | Absent on stories; partial elsewhere | `ops_a11y_contract_test.exs:115-133` checks shell landmarks and one `h1`, not axe. Axe runs only in advisory `admin_contrast_matrix.spec.ts:1-30` and `scanNonContrastA11y` in required `operator.spec.ts`. |
| d. Unmocked requests fail the story | Absent/N/A | See §5. |
| e. No new lint/type problems | Present | `mix verify` runs format, compile `--warnings-as-errors`, Credo strict, tests, docs (`dev/mix/tasks/verify.ex:15-34`). |
| f. No avoided words in UI copy | Partial | Only status wording. |
| g. No untranslated/blank translations | Absent | No i18n layer; record the decision. |
| h. No unused files/exports/deps | Partial | Credo/deps checks, `verify.workspace_clean`; no export-level unused check. |
| i. First-load size budget | Absent | No bundle-size check. |
| j. Every job has a story; every tag has a job | Absent | Only `JOB-03`. |

### §12 CI

Cheap checks run in parallel (`core`, `package`, `repository-contracts`, `backend`, `ops-ui`, `ecommerce-mounted`; `ci.yml:40,143,166,253,444,495`). `scripts/ci/pre_push.sh` gives a cheap local subset. No cheap-gate serialization. The full browser lane `ecommerce-e2e` is advisory and schedule/dispatch only (`ci.yml:731-733`) and failed 7 of 8 nightlies unnoticed (`CI-EFFICIENCY.md:51,161`).

## Checks that are vacuous or weaker than their names

1. **`data-phx-error` render check is admitted vacuous.** `catalog_render_all.ex:51-53` says LiveView/storybook never emit it server-side; kept "for requirement wording".
2. **Provenance "Mounted" proof is a substring, not an assertion.** `catalog_checks.ex:272-288` only requires the named test file to contain the scenario id or claim literal; an id in a comment passes. 11 variations use `render only` (`storybook/areas/*.story.exs`).
3. **`@no_story` is an unbounded exemption.** 48 components and 4 routes listed with reasons like "Phase 198 or later" (`catalog_contract_test.exs:48-119`); the stale check fires only when a story covers the key or the key disappears; the list is never required to shrink.
4. **`ops_a11y_contract_test` is shell markers, not a11y.** Skip link, one `h1`, landmark labeling; no axe, no focus, no contrast.
5. **CSS regex contracts prove declarations, not rendering.** `design_tokens_contract_test.exs:27-30,86-111`, `shell_chrome_token_contract_test.exs:20-27`, `surface_depth_token_contract_test.exs`, much of `reskin_static_contract_test.exs` read `app.css` text; a later cascade rule can satisfy the test while the computed screen differs.
6. **`harness.spec.ts:3-4` is a literal placeholder** (`expect(1 + 1).toBe(2)`).
7. **Screenshot captures are not regression tests** (`UI-REVIEW.md:48`).
8. **The fidelity probe is explicitly non-gating** (`catalog-fidelity-probe.mjs:4-6`).
9. **Copy coverage has admitted holes** (`copy_rules.json:9-15`).
10. **Story copy checks ignore required text.** `catalog_checks.ex:329-335` evaluates only forbidden entries on stories; required phrases are checked only on the 33 mounted surfaces.
11. **The full UI lane is advisory and was red unnoticed** (7 of 8 nightlies).
12. **Fixed sleeps remain** in several e2e specs (`phase1_screens.spec.ts:24-71`, `theme-grid.ts:154`, `admin_screenshot_matrix.spec.ts:226`, `ops_reskin_contract.spec.ts:1903`).
13. **Only some specs fail on page errors** (`ui-review.mjs:655`, `phase173_shell.spec.ts:302`).
14. **The non-vacuity guard at `catalog_contract_test.exs:200` is trivially true** with two themes.

## What does not transfer to Elixir/LiveView

| Manual advice | Why not | Equivalent |
|---|---|---|
| Storybook 9 args + router + real providers; mount at a URL | `phoenix_storybook` 1.5 stories are server-rendered variations of a component function; no play function (`variation.ex:48`) | Static variation over the same view-model the LiveView renders, plus a seam test comparing story output to the mounted page |
| MSW handlers, catch-all 501 | Static stories make no HTTP calls | Raw-wire fixtures, closed enums, recorded payloads, live backend smoke; for mounted tests, a strict stub that raises on unexpected calls |
| `play` assertions, `userEvent`, `waitFor` | No browser story runtime | LiveViewTest event/redirect/async assertions plus an expectation manifest in the render pass |
| Reset stores/localStorage/session | No client stores in static stories | `FixtureEnv` app-env save/restore and clock file; pure builders |
| Named viewports and a phone story per page | The frame is per story (`frames.ex:13`), not per variation | `Frames.phone()` + a phone story, or Playwright at 390 against the real screen |
| Tags by tier/job, filter by tag | `phoenix_storybook` 1.5 has no tag support | Tier folders + `job/0` + the Jobs page; a job-coverage test replaces tag filtering |
| Publish Storybook with each PR preview | No static export/hosted catalog | CI artifact or a static export step |
| Loading story holds a request open | Server-rendered loading is an assign/browser async state | Render the loading view state as a variation; prove the transition in a LiveView test or a delayed Playwright stub |

## Three highest-value gaps, ranked

1. **No coverage forcing function for screens, states or jobs.** 2 of 6 screens; 48 of 53 components exempt; no loading or phone state; only `JOB-03` has a flow; 11 variations have no behavioural proof. `@no_story` never has to shrink. **Close:** shrink-only ledger with a count ceiling; job coverage; per-screen state declaration; `Frames.phone()` and loading variations; fill screens in job order. Cost 0.5–1 d for the ratchet, 1–3 d per missing screen state, 1–2 wk for the four screen stories. Lane: required `ops-ui`.
2. **Stories cannot fail on their own behaviour, and the proof is not executed.** **Close:** an `expects/0` (or test-side manifest) of present/absent text per variation, run in `catalog_contract_test`; require a seam test (`HtmlCanon.canon` + scenario id) for every non-primitive story; cap or eliminate `render only`. Cost 2–3 d for the 16 stories; negligible lane time. Lane: required `ops-ui`.
3. **The rendered-quality gate is advisory, nightly and partly one-off.** No axe on stories, no story geometry sweep, no standing pixel baseline; the full browser suite failed 7 of 8 nightlies unnoticed. **Close:** a DB-free Playwright sweep over the storybook manifest (console/page errors, overflow, axe WCAG 2.2 AA, targets, 200% text, computed tokens, focus, nav ARIA, copy/accessible names); screenshots later. Cost 2–3 d for the sweep, 3–5 d for baselines; ≈2–5 min with sharding. Lane: new path-scoped `ops-ui-sweep`, advisory first.

## Bottom line

The repo is not missing the hard infrastructure; it is missing the **forcing functions**. The language system, fixture truth, frozen clock, seam equality and planted-failure culture are already better than most implementations of the manual. What it needs next is a shrink-only coverage ledger (screens/states/jobs/components), a per-variation assertion manifest with a real seam-proof requirement, and a storybook browser sweep that is actually read.
