# Milestones

## v1.51 Agent diagnosis (Shipped: 2026-12-28)

**Phases completed:** 3 phases, 7 plans, 0 tasks

**Key accomplishments:**
- (none recorded)

---

## v1.50 Adopter-ready (Shipped: 2026-12-24)

**Phases completed:** 4 phases, 10 plans, 18 tasks

**Closeout:** The maintainer approved the Phase 199 verification override on 2026-12-24. The [audit](milestones/v1.50-MILESTONE-AUDIT.md) preserves the missing enforcement evidence and the testing guide limitation. Known verification overrides include one new phase exception and four previously acknowledged items.

**Key accomplishments:**
- Shipped the backfill fix, promotion guidance, testing guide and walk fixes through 0.4.2. Repeated the failed tasks against the published package.
- `Scrypath.apply_settings/2`, declared sortable attributes sent and compared as sets, and a golden path that now runs from its own fences against a keyed Meilisearch
- `:oban` status and failed work now read the running instance's `oban_jobs`, or say the queue was not read, and retry by id picks the retryable job
- Status, failed work and reconcile now read the newest tasks of each status, succeed past 1,000 tasks, say when the history is partial and refuse to show a hidden history as empty
- Managed reindex now works on a fresh install and a second time, every write names the document id as primary key, and neither reconcile nor ScrypathOps offers to put older data back

---

## v1.49 Catalog foundation (Shipped: 2026-11-25)

**Phases completed:** 3 phases, 13 plans, 37 tasks

**Closeout:** override, chosen by the maintainer on 2026-11-25. The three phase verifications passed
but predate the storybook review changes, so the tool grades them stale; an integration check and a
security check ran on the newer code, and the last fixes were checked by the closing session only.
Phase 198 was cut. Audit `tech_debt`. Known verification overrides: 4 newly acknowledged (195 to 197
freshness, 198 not run), 4 earlier artifact acknowledgments still suppressed.

### Known Gaps

- SCALE-01, SCALE-02, SCALE-03: cut with Phase 198; the remaining breadth is CATB-01 (v1.51).

**Key accomplishments:**
- phoenix_storybook 1.5 mounted at /storybook in dev and test only, behind an outside-the-quote route guard, with prod graph, route table, Docker script and tarball absence proofs that each have a planted failing case.
- Five primitives render through the real storybook iframe route in light and dark with the production stylesheet and the nine operator hooks, and the same render-all code is proven to fail on a raising story, an empty story and unknown variation ids.
- The storybook costs the hosted `ops-ui` job 517 s cold on the PR and 620 s cold on the first main run, and 378 s warm, against a 368 s baseline; the 620 s sample tripped the cold trigger, the maintainer chose to continue, the phase PR (#171) is merged and the decision is recorded in `GO-NO-GO.md` and an ADR 0001 amendment.
- A dev/test-only `fixtures/scrypath_fixtures` project whose pure closed-enum builders feed raw Meilisearch task maps and Oban job maps through a fake client to the real `Scrypath.sync_status/2`, rendered by LiveViewTest on `/ops/health` as a neutral pending verdict with nothing failed, plus a DB-free eleven-invariant check that runs first in the ops `test` alias.
- The new top-level `fixtures/` is now accounted for in every boundary the repository draws: CI classifier, formatter, namespace fence, Hex package, a path-dependency-aware boundary row, the direct and mounted integration probes, the Docker verify script, the Dockerfile and `.dockerignore`. The README records the exit rule and the phase173 deletion trigger, and a root contract test pins them. Every new check has a planted failure that asserts its own cause.
- The fixture shapes now rest on 31 payloads recorded from a real Meilisearch v1.15.2 server instead of memory: builders and the fake client are checked against them, every failure string comes from a closed table with a resolving source, two renders at different clocks are proven to differ only in time text, and the swap-task blind spot is recorded as finding F3.
- Ten named scenarios across Shopadelic, Logistify and Wikily, all built from raw wire shapes and checked through the real normalizers, drift code and operator posture, with an F1 stress state kept apart and labelled, and every one of 21 check invariants planted and proven to fail for its own cause.
- The last fixture rules (hostile text as escapes in one stress variation, a deterministic bulk digest, provenance and denied-word and purity lints, each with a planted failure) landed, and the whole phase shipped as PR #174 with every required check green on the exact head and a measured hosted cost of about zero seconds over a same-day control.
- The JOB-03 journey is green on the unmodified LiveView code, the stale-sudo return defect (D1) is fixed with a test that fails without the fix, and the storybook now serves from a database-free loopback server in the product font.
- Search health now renders through shared function components over a pure `Posture.build/3`; three glossary-tier stories show the same markup the page does, and a canonical-tree parity capture over 54 pages shows no change from the commit before the extraction.
- Failed sync now renders through shared function components over a pure `FailedSyncView.build/4`; six stories show the same markup the page does, a parity capture shows no change from the commit before the extraction, and the catalog contract test now fails on identical variations and broken DOM hygiene.
- Sync and index's two recovery areas now render through a pure `RecoveryView` and shared components, which fixes defect D3 (the page crashed on an unresolved recovery handle) by construction; the JOB-03 Job story exists; and the catalog contract test now covers coverage, provenance and copy as ledger row 11 of 12.
- The storybook now opens on a Start here page that says where it comes from (`main@sha`, served HEAD, checkout, frozen time); `npm run ui:preflight` checks it independently of the 4002 preview and refuses an old or foreign one; the whole phase shipped as PR #177 (squash `33aac70f`) with every required lane green on the exact head; both preview surfaces now serve that `main` from the retained checkout with the 4002 data untouched (the storybook on 4013, because another project holds 4003); and the Pause 1 note, the 4013 deviation and the hosted cost record are written. The run stops here and waits for the maintainer.

---

## v1.48 Discovery and onboarding (Shipped: 2026-11-21)

**Phases completed:** 2 phases, 6 plans, 18 tasks

**Key accomplishments:**
- TRUTH-01 scanner that derives 60 repo-only task names from the task trees, judges every shipped sentence, list item, table row and fence against a source-checkout qualifier, and now reports zero violations on the real shipped files with all 291 existing doc pins still green.
- The shipped-docs invariant now runs on the real Hex-shipped files in the same commit that rewrites the PROJECT.md Canonical Adopter Contract and the Table B pins; the README claims the trim will remove already live, pinned, in their owner guides; and a 31-claim owner map is checked by tests that read each owner's file.
- TRUTH-03: the built extras pages are scanned for self-links, unresolved links and dead anchors inside the existing docs build, a source rule keeps every repository-path link in the 33 docs-extra markdown files an absolute `blob/main` URL, and the 21 links that failed one or the other are fixed at the source.
- The README is now 590 words (fit and non-fit, installation, one quick path that ends in a real `Scrypath.search/3` result, three absolute HexDocs links), every link resolves offline, every README pin was re-pointed to its owner before the trim, and the golden-path config snippet finally matches what `Scrypath.Config` reads.
- The HexDocs sidebar now has six job-named groups with the golden path second in a five-item first group, a config test and a built-sidebar test fail every grouping mistake ExDoc ignores, and `guides/overview.md` is a 226-word reading order at the same URL with every pin carried.
- Four mechanical guards now keep the install line, own-docs URLs, README/golden-path snippets and banned wording from drifting, each proven both ways: real files pass, and in-memory planted failures fail.

---

## v1.47 Brand completion (Shipped: 2026-11-20)

**Phases completed:** 4 phases, 8 plans, 10 tasks

**Key accomplishments:**
- The website now builds its colors, fonts, lockups, favicons and social card from the pinned brand files, serves under the production `/scrypath/` shape, and has a static contract and a browser check that already fail on the old identity.
- The website now renders in the pinned plum and orchid identity with a Light, Dark and System picker, the old website palette can no longer return, and no site copy names a task the Hex package does not ship.
- The website deploy now has path filters that watch `brand/
- Status wording glossary section first, then the Searchable, Last succeeded and Control room strings follow it, each guarded by a row in one JSON table that one `ops-ui` ExUnit test validates, scans and renders, with planted failures run through the same helper code.
- Host-queue work now reads queued and schema aggregates read pending, each guarded by a table row on an anchored rendered surface; the promotion dialog's Cancel focus is asserted in the required lane; the `ops-ui` path pattern covers every path the table scans, proved by behaviour; one gate run per tested SHA is recorded in a receipt.
- The demo storefront now serves the pinned light favicon, and the old brand directory, its two readers and every allowlist entry are gone, with the retired-identity ratchet walked from 5 entries and 197 hits down to 0 and 0 in three ordered commits.
- Five source invariants on ops-authored source, an unthemed-favicon tripwire with a path-and-bytes consumer scan, a ledger reworded by gate name that names brand/tokens.json as the single token authority, and one repository_contracts plus one core run that passed on the final code head `ce250655`.

---

## v1.46 Brand foundation and re-skin (Shipped: 2026-11-19)

**Delivered:** The plum/orchid scry/path identity is adopted across ScrypathOps, the README and HexDocs, pinned offline and guarded so retired identity values cannot return. Phases 189 (website) and 190 (catalog-free wording) were deferred to v1.47 by the maintainer.

**Phases completed:** 186-188; 3 phases, 16 plans, 27 of 29 requirements (SITE-01 and COPY-01 deferred). The CLI's task count (2) is an extraction artifact; no task total is claimed.

**PRs on main:** #137 (Phase 186), #138 (Phase 187), #139 (Phase 188), #143 (audit fix: standalone ops favicon rendered black; hex.pm README note corrected).

**Key accomplishments:**

- Phase 186: the 44 adopted brand files (326,773 B) are byte-pinned and checked offline by `mix verify.brand`; one Node test ties both ops theme blocks to the pinned tokens and keeps retired colors out of the repository; `ops-ui (path-scoped)` is a required check; 8 of the 12 allowed new required gates used.
- Phase 187: ScrypathOps in both themes with the brand fonts served from the mount prefix, one four-word sync-status vocabulary (Failed, Retrying, Pending, Clear), one Plum button per scope, contrast and focus checks, and no change to host pages outside ops.
- Phase 188: the README brand header, HexDocs logo, favicon and a docs-owned code stylesheet, proved by one real `mix docs` build inside the root suite; the superseded brand prompt is deleted.

**Audit:** `tech_debt`; no unsatisfied requirement and no broken flow; all three Nyquist records compliant; the integration check found two real defects (black ops favicon, wrong hex.pm README note) and both were fixed before close. See [audit](milestones/v1.46-MILESTONE-AUDIT.md).

**Known verification overrides: 3 carried.** The close ran as `override_closeout` because (1) the CLI marks all three phases' verification "stale" (later phases edited files an earlier verifier covered; the cross-phase audit re-ran the relevant checks on main instead), (2) the roadmap lists Phases 189 and 190 as unstarted (closed with `--force`; they move to v1.47), and (3) one Phase 186 deferred note about a `mix docs --warnings-as-errors` failure was acknowledged because it is fixed on main.

**Not proven:** how the new look reads (no person or independent reviewer judged the rendered screens); the README header image on the hex.pm page (it 404s there until the header URLs are commit-pinned before the next Hex release); the browser computed-style specs run on dispatch and nightly, not on every push. `deep-quality` stays an advisory red (cloak via optional sigra).

**Carried to v1.47:** SITE-01, COPY-01, the `brandbook/` and old token-tooling cleanup, the demo favicon, a refreshed retained preview, and the Release Please repository setting.

---

## v1.45 Foundation and CI (Archived locally: 2026-11-01; merge/publication separate)

**Delivered on branch:** Reliable full browser/cache verification, unpackaged maintainer tooling, lean explicit dependency/runtime graphs and executable UI quality foundations preserving supported visible behavior.

**Phases completed:** 182–185; 4 phases, 38 plans, all 21 requirements. **Task accounting:** 79 planned task blocks; summary formats are inconsistent, so the CLI's 45 is an incomplete extraction rather than the milestone task total. No complete measured actual-task total is claimed.

**Key accomplishments:**

- Complete mounted/standalone browser inventory with source-bound raw outcomes, bounded artifacts and owned cleanup.
- Safe graph/toolchain/lock-aware BEAM reuse and checked Docker build handoff with real warm/cold/fallback/lock-change evidence at their original sources.
- Test-only maintainer tooling outside Hex, proven through actual archives, installed/path consumers and durable rejecting mutations.
- Explicit Telemetry and approved Req/Sigra admission, lean diagnostics/mail/assets dependencies, independent static-build/runtime graphs and reconciled proposal/advisory evidence.
- Required literal/contrast/focus/token drift checks, both real CSS bundles, preserved routes/caller ownership, exact 61-case held-out and global image/copy/state proof, and retired paid/mock review paths.

**Audit:** `tech_debt`; requirements 21/21, phases 4/4 at original report cutoffs, integration 21/21 and flows 6/6; all four Nyquist records compliant. All recorded debt and residual v1.44 debt carry forward explicitly. Cloak/Cloak Ecto remain affected/unaccepted; deep-quality failure is not hidden.

**Closeout type:** `override_closeout`, authorized by the maintainer on 2026-11-01 for stale historical phase reports 182–184 and documented debt, subject to fresh candidate/final-source CI. Reports were not refreshed or relabeled. Known artifact acknowledgment overrides: 0 newly acknowledged, 2 carried forward from a prior close (see STATE Deferred Items). Three historical phase-freshness overrides are additional and distinct. Quick tasks remain untouched.

**Verification:** Fresh local core and repository gates pass at the committed archive/test-path source; [local evidence](milestones/v1.45-LOCAL-VERIFICATION.json) pins logs and commands. Candidate [run 41329869930](https://github.com/szTheory/scrypath/actions/runs/41329869930) passed the five required jobs, coverage, immutable attestation and full-browser proof at its own pre-archive SHA. The downloaded attestation digest matches GitHub. All archive/tracking writes precede final committed-source machine acceptance. The required five jobs, coverage and immutable attestation must pass through the canonical command. Candidate and terminal receipts remain outside the checkout; these tracked bytes cannot assert a later terminal outcome. See [closeout](milestones/v1.45-CLOSEOUT.md).

**Stats at audit cutoff:** `v1.44..d5ce0435`, 551 execution/tracking commits, 396 files changed, 60,829 insertions / 2,040 deletions including planning, 2026-10-26–2026-11-01. Tracked source at that cutoff: 81,987 Elixir lines (.ex/.exs), 31,839 JavaScript lines (.js/.cjs), 10,743 CSS lines. Later archive/test-path bookkeeping is separate.

**Delivery limits:** No merged-main, published-package, independent-review, broad accessibility or design approval. Original receipts keep their actual identities. Retained preview and its source-staleness stop are unchanged; unrelated config is excluded.

**Archives:** [roadmap](milestones/v1.45-ROADMAP.md), [requirements](milestones/v1.45-REQUIREMENTS.md), [audit](milestones/v1.45-MILESTONE-AUDIT.md), and `milestones/v1.45-phases/`.

**What's next:** After terminal acceptance, `$gsd-new-milestone v1.46` selects/confirms the next rolling-roadmap scope. No successor phase starts automatically.

---

## v1.44 Sync correctness (Archived locally: 2026-10-26; merge/publication pending)

**Delivered on branch:** Consistent loader-backed sync and complete full-key
paging, bounded work, safe related jobs, observable workers and compiler-checked
optional hooks.

**Phases completed:** 178–181; 4 phases, 17 plans, **45 tasks**, 15 requirements.
The CLI reported zero tasks/accomplishments because it did not recognize the
summary shape; task blocks and summary actuals independently agree on 45.

**Key accomplishments:**

- Shared-loader backfill/reindex with preload and custom-loader parity.
- Lexicographic composite-key paging and full cursor reporting, proven on SQLite/Postgres.
- Fixed-size load/write/job chunks with combined task results and reindex waits.
- Loaded related resolvers, shared queue uniqueness and safe malformed-job cancellation.
- Stable worker spans, counted missing-ID removals and one enforced telemetry catalog.
- Documented optional schema callbacks and an actual isolated no-Oban absence proof.

**Audit:** `tech_debt`; 15/15 requirements, 4/4 phases, 8/8 integration paths,
7/7 library flows; all four Nyquist records compliant. The 19 recorded debt
items are carried forward, with no blanket security-risk acceptance.

**Closeout type:** override_closeout for historical artifact deferrals only;
Phases 178–180 were actually reverified, not overridden. Known verification
overrides: **2 newly acknowledged, 0 carried forward by the CLI from a prior
close** (Phase 124 owner gate and Phase 173 shell note; see STATE Deferred Items).
Their older narrative deferrals remain historical. Quick tasks are untouched.

**Verification:** fresh core 953 tests + 5 properties, targeted 405 + 1, real
Postgres 15 + 1, zero failures; actual no-Oban absence proof. Final archive
source is checked after all tracking commits; its receipt stays external to
the tested tree. Existing candidate run 40369591304 at `433c8343` is retained
with its original source identity. No new independent review is claimed.

**Stats:** `fcb9b638..f718c4a9`, 201 execution/tracking commits, 158 files changed,
21,251 insertions / 841 deletions (includes planning), 2026-10-25–2026-10-26.
Later closeout bookkeeping is separate.

**Delivery limits:** PR #122 remains open; no merged-main or Hex publication
evidence is claimed. Dependency advisory failures and the full-browser lane's
20 failures remain visible. The local planning tag follows terminal checks.

**Archives:** `milestones/v1.44-{ROADMAP,REQUIREMENTS,MILESTONE-AUDIT}.md` and
`milestones/v1.44-phases/`.

**What's next:** `$gsd-new-milestone` for v1.45 foundation/CI, after this
closeout; no phase replay or automatic successor activation.

---

## v1.43 ScrypathOps UI refinement (Shipped: 2026-10-25)

**Delivered:** A calmer, consistent six-surface operator workspace across inspect → recover → verify: neutral light/dark/System foundation, local status cues, truthful operational time and copy, a clear failed-work action hierarchy, separated repair and promotion evidence, and clearer Search and Playbooks.

**Phases completed:** 173–177; 5 phases, 21 plans, 20 requirements (OPUX-09–OPUX-28). Phase verifications passed 41/41, 19/19, 43/43, 75/75 and 69/69 must-haves.

**Release:** first shipped in `scrypath` 0.3.16 (#100). 0.3.17 (#115) followed as a sync hotfix outside this milestone.

**Closeout:** [CI run 40204029522](https://github.com/szTheory/scrypath/actions/runs/40204029522) on merged main `ebed49b5199d369306527caa7bb69aa0b1db5a36` passed all five required jobs, coverage and `closeout-attestation`; see `reference/v1.43-final-receipt.json`. It closed T-177-05. T-177-06 (medium, below threshold) stays open and is not accepted. The maintainer waived only the formal-review gate; no formal review is claimed.

**Archives:** `milestones/v1.43-{ROADMAP,REQUIREMENTS,MILESTONE-AUDIT}.md`, `milestones/v1.43-phases/`.

**What's next:** the approved rolling roadmap in `reference/ROLLING-ROADMAP.md`, starting with v1.44 sync correctness.

---

## v1.42 ScrypathOps operator/admin UI (Shipped:2026-10-04)

**Delivered:** Consistent, accessible six-surface operator UI and schema-preserving incident recovery verified against newly accepted work, exact backend task and active-index document.

**Phases completed:** Phase172;1 phase,8 plans,17 plan tasks,8 requirements. The CLI initially counted only the first summary's task field;17 is the actual count of task blocks in the eight plans.

**Key accomplishments:**

- Shared48-component token authority, readable controls, responsive layout, coherent copy and one shortcut hint.
- Semantic schema/mode controls and complete file-dialog keyboard, validation and stable focus lifecycle.
- Exact allowed-schema handoffs; honest accepted/unknown/terminal recovery outcomes and independent guarded promotion.
- Existing CI lanes prove104 browser and4 mounted cases, AA contrast, geometry/focus and root/Ops behavior; direct image review is source/state-bounded, with no paid judge or routine UAT.
- PR91 and ReleasePleasePR92 delivered the warranted Scrypath0.3.15 patch; run37181522723 passed publication and tag parity. Disposable verification state cleaned; preview4012 retained.

**Audit:** passed —8/8 requirements,1/1 phase,6/6 connections,5/5 flows; independent phase verification38/38 truths. Zero new or carried-forward artifact acknowledgments. Classifier/prohibition limits are prominently retained, without fabricated approvals. Earlier v1.41 historical debt remains in its archive.

**Stats:** implementation/review range3c83a58→135517b:104 files,11104 insertions,2151 deletions (includes planning). Delivered main3ad154a; release8dd20e8. Work2026-10-03→2026-10-04.

**Archives:** `milestones/v1.42-{ROADMAP,REQUIREMENTS,MILESTONE-AUDIT}.md`, `milestones/v1.42-phases/`.

**Finalization:** completion/archive records are committed before final exact-source attestation. The final SHA/receipt stays external; no future successful run is preclaimed here.

**What's next:** Awaiting new maintainer-selected scope. `$gsd-new-milestone` starts that next cycle; no phase replay is appropriate.

---

## v1.41 Readiness Gate Follow-Through (Archived: 2026-10-02; planning record, with Scrypath 0.3.14 published during the milestone)

**Phases completed:** 4 phases (168–171), 19 plans, 30 plan tasks, 9 requirements

**Key accomplishments:**

- Completed four-graph dependency remediation and automated graph-proof safeguards, delivered tenant/facet corrections, and published Scrypath 0.3.14 with verified tag/Hex parity.
- Completed exact-main closeout and recorded the actual maintainer's six-condition **NOT READY** decision at issue #86 comment 5940381507. The dated decision and its cutoff are unchanged.
- Added supplemental DOC-03/GATE-05/CLOSE-04 traceability and made shift-left verification plus freeze/tracker separation a durable project default.
- Resolved the Phase 170 tracker conflict through the explicitly authorized planning-side replacement, preserving both preterminal files byte-for-byte and keeping the frozen `8c271…` attested snapshot's historical 17/18 state distinct from current 8/8 GSD tracking.

**Milestone audit:** `tech_debt` accepted for closeout — 9/9 requirements, 4/4 phases, 6/6 integration paths, and 3/3 end-to-end flows; no requirement or product integration gaps. Nyquist validation records for Phases 168–170 remain nonblocking planning debt; Phase 171 is validated. No tests, product/release workflows, or routine UAT were rerun for the tracker repair or archive. See `milestones/v1.41-MILESTONE-AUDIT.md`.

**Archives:** `milestones/v1.41-ROADMAP.md`, `milestones/v1.41-REQUIREMENTS.md`, `milestones/v1.41-MILESTONE-AUDIT.md`, `milestones/v1.41-phases/`

**What's next:** No successor milestone is approved. Keep the release train idle until concrete maintenance, adopter, bug, proof-drift, or strategic evidence supports owner-approved scope.

---

## v1.40 Readiness Evidence Closure (Shipped: 2026-09-27)

**Phases completed:** 3 phases, 8 plans, 16 tasks

**Key accomplishments:**

- Reproduced and corrected tenant-scope leaks across single, multi, and facet search, and fixed Meilisearch facet keyword-filter encoding.
- Proved the named Phoenix host's persisted-membership tenant isolation through repository-path and freshly built package runs.
- Traced read-only mismatch inspection through ID-bounded repair to terminal task success and visible search; reused the delete receipt only after a 16-path freshness comparison.
- Recorded a dated six-condition **NOT READY** assessment, preserving the Mint advisory, UNKNOWN cutoff, release-reference mismatch, and bounded evidence limits without starting operator UI work.
- Closed final phase tracking at `343e20be66ab0c17f62b95138203c86e868bd1ee`; exact-SHA run [36361116862](https://github.com/szTheory/scrypath/actions/runs/36361116862) passed all five required jobs, coverage, and closeout attestation with immutable artifacts.

**Milestone audit:** `tech_debt` accepted for closeout. Requirements, phases, integration paths, and end-to-end flows passed 11/11, 3/3, 11/11, and 5/5 respectively. Nyquist coverage is compliant for all three phases. The unresolved Mint advisory and condition 6 UNKNOWN remain in the dated **NOT READY** assessment; release-reference and inherited assumption limits remain explicit. See `milestones/v1.40-MILESTONE-AUDIT.md`.

**Final tracking closeout:** [CI run 36361116862](https://github.com/szTheory/scrypath/actions/runs/36361116862) passed on `343e20be66ab0c17f62b95138203c86e868bd1ee` after Phase 165/166 verification refresh. Coverage artifact `10945688213` and closeout artifact `10946086040` have recorded immutable digests in the audit. Earlier same-SHA run 36360456437 hit a mounted-service startup timeout; the same-source retry passed. This milestone is a planning archive, not a Hex release.

**Stats:** 77 files changed, 10,725 insertions, 75 deletions across 62 commits from 2026-09-26 to 2026-09-27 (range `512a3360` → `343e20be`, through final phase-tracking verification).

**Archives:** `milestones/v1.40-ROADMAP.md`, `milestones/v1.40-REQUIREMENTS.md`, `milestones/v1.40-MILESTONE-AUDIT.md`, `milestones/v1.40-phases/`

**What's next:** No next milestone is approved. Keep the release train idle until new concrete evidence and owner-approved scope exist; operator UI remains gated on a passing readiness assessment and maintainer availability.

---

## v1.39 Pre-Operator UI Quality Readiness Ratchet (Shipped: 2026-09-26)

**Delivered:** An evidence-led non-UI readiness assessment with a 24-claim baseline, explicit findings dispositions, and a fail-closed readiness decision. The decision is **NOT READY** because conditions 3 and 6 remain unknown; no operator UI work is authorized.

**Phases completed:** 3 phases (162–164), 7 plans, 14 plan tasks

**Key accomplishments:**

- Established a 24-claim readiness baseline with source, freshness, scope, and limitation details across adopter and operator work.
- Added structural checkers and claim-by-claim triage that distinguish behavior defects, evidence gaps, and product opportunities.
- Dispositioned all 24 claims; no material Scrypath-owned finding or qualifying follow-up candidate was established.
- Recorded the six-condition **NOT READY** outcome with conditions 3 and 6 unknown; the assessment does not authorize operator UI work.
- Reconciled release, package, support, CI, planning, and task-owned cleanup evidence.

**Milestone audit:** `tech_debt` accepted for closeout. All 11 requirement checkboxes are complete and all 3 phase verifications pass. The audit cross-reference marks GATE-01/02/03 partial because Phase 164's summary omits `requirements-completed` frontmatter; Nyquist metadata follow-up remains for Phases 163 and 164. See `milestones/v1.39-MILESTONE-AUDIT.md`.

**Final closeout:** [CI run 36257182675](https://github.com/szTheory/scrypath/actions/runs/36257182675) passed on final commit `dc400b2b57aec0ca6b0ef16c9477d266fd41a433`, including required jobs and closeout attestation. The annotated remote tag `v1.39` resolves to that exact commit.

**Candidate closeout:** [CI run 36256740130](https://github.com/szTheory/scrypath/actions/runs/36256740130) passed on commit `03d5b884af75d4472447d7b8abd102e61d07d076` with all five required jobs, coverage, and closeout attestation. The optional `ecommerce-e2e` lane failed its mounted-web startup-stability check; it is not a required closeout job, and this run did not establish a product defect.

The successful final closeout supersedes the candidate run for release authorization. The dated readiness decision above remains NOT READY; successful closeout alone does not reassess its unknown conditions.

**Stats:** 53 files changed, 6,705 insertions, 57 deletions across 58 commits from 2026-09-25 to 2026-09-26 (milestone execution range; excludes closeout commits).

**Git range:** `9a0f9164` → `70891bd`

**Archives:** `milestones/v1.39-ROADMAP.md`, `milestones/v1.39-REQUIREMENTS.md`, `milestones/v1.39-MILESTONE-AUDIT.md`, `milestones/v1.39-phases/`

**What's next:** No next milestone is approved. Keep the release train idle until concrete evidence and maintainer approval establish new scope; operator UI remains gated on a passing readiness assessment.

---

## v1.19 archive: v1.19 — Production adoption proof and hardening (Backfilled: 2026-09-24)

**Note:** Synthesized from archive snapshot by `$gsd-health --backfill`. Original completion date unknown.

---

## v1.1 : Scrypath (Backfilled: 2026-09-24)

**Note:** Synthesized from archive snapshot by `$gsd-health --backfill`. Original completion date unknown.

---

## v1.0 : Scrypath (Backfilled: 2026-09-24)

**Note:** Synthesized from archive snapshot by `$gsd-health --backfill`. Original completion date unknown.

---

## v1.38 Packaged Adopter Proof (Shipped: 2026-09-25)

**Phases completed:** 2 phases (160–161), 7 plans, 14 plan tasks

**Key accomplishments:**

- Added a deterministic package-backed Phoenix proof that builds the Hex artifact, compiles a clean consumer against it, and runs inline, Oban, and related-data live scenarios with owned-resource cleanup.
- Wired path-backed and package-backed proof plus documentation drift contracts into the existing advisory CI service lane.
- Updated Mint to 1.10.1 and hpax to 1.1.0 to clear the identified advisories; retained clean deep-quality and package gates.
- Merged Phase 161 and Release Please PRs after exact-head checks; confirmed post-merge main CI, Hex 0.3.13 publication, versioned HexDocs, clean-consumer compile, and package-to-tag parity.
- Established and used an automation-first GSD acceptance policy: complete routine software verification from executable evidence and hand off only irreducible external decisions or checks.

**Milestone audit:** Passed with nonblocking tech debt — 8/8 requirements, 2/2 phases, 5/5 integration connections, 2/2 end-to-end flows, and 2/2 Nyquist validations. The live Phoenix proof remains advisory; PR merges had maintainer authorization but no GitHub review object. See `milestones/v1.38-MILESTONE-AUDIT.md`.

**Archives:** `milestones/v1.38-ROADMAP.md`, `milestones/v1.38-REQUIREMENTS.md`, `milestones/v1.38-MILESTONE-AUDIT.md`, `milestones/v1.38-phases/` · **Release:** Hex `scrypath 0.3.13`, tag `scrypath-v0.3.13`.

**What's next:** No active milestone. Keep the green-main release train idle until concrete maintenance, adopter, bug, proof-drift, or strategic evidence authorizes work.

---

## v1.37 Code Quality Ratchet (Shipped: 2026-08-26)

**Delivered:** A behavior-preserving non-UI quality ratchet spanning runtime safety, dependency structure, orchestration boundaries, verification ergonomics, CI/release trust, measured performance, and exact-SHA automated closeout.

**Phases completed:** 12 phases (148-159), 8 native Phase 159 plans, 10 recorded plan tasks; Phases 148-158 were executed directly and indexed retrospectively.

**Key accomplishments:**

- Hardened external-input, secret, transport, telemetry, and backend-task polling boundaries without changing public APIs.
- Removed runtime dependency cycles and separated metadata/composition, neutral write results, settings, search, and failed-work responsibilities behind compatible facades.
- Added capability-named verification commands and a lean independent CI graph covering supported BEAM tuples, optional-dependency absence, static analysis, package truth, and required mounted ecommerce proof.
- Secured the release proof chain with immutable action pins, least privilege, package/publish/consumer/HexDocs/parity ordering, and actionable credential-safe diagnostics.
- Established reproducible performance baselines, rejected unsupported optimization, and closed the quality ledger with no unresolved compatible high- or medium-leverage findings.
- Added scheduled/manual source-SHA-bound coverage evidence and fail-closed candidate/final exact-SHA authority, leaving zero pending human verification or UAT debt.

**Milestone audit:** Passed — 31/31 requirements complete, with a bounded four-row TEST-01 chronology waiver; 12/12 phases, 10/10 integrations, and 8/8 end-to-end flows. See `milestones/v1.37-MILESTONE-AUDIT.md`.

**Closeout classification:** `override_closeout` was owner-approved solely because Phases 148-158 used direct execution plus retrospective SUMMARY/VERIFICATION/VALIDATION indexes, so the canonical manager reports zero native plans and `verification: not_required` for those eleven phases. Product delivery and automated evidence passed; this is an artifact-shape exception, not open implementation or UAT debt.

**Stats:** 180 files changed, 9,158 insertions, 2,906 deletions across 60 commits on 2026-08-26.

**Git range:** `bc2f59a` → `55d6706`

**Archives:** `milestones/v1.37-ROADMAP.md`, `milestones/v1.37-REQUIREMENTS.md`, `milestones/v1.37-MILESTONE-AUDIT.md`, `milestones/v1.37-phases/`

**What's next:** No active milestone. Keep the green-main release train idle until concrete maintenance, adopter, bug, proof-drift, or strategic evidence authorizes work.

---

## v1.36 Dependency Security Remediation (Shipped: 2026-08-25)

**Delivered:** Four independently audit-clean Mix dependency graphs with behavior-preserving Req, Phoenix/Ecto, standalone Ops, and mounted ecommerce proof, plus a required zero-touch browser gate.

**Phases completed:** 4 phases (144-147), 12 plans, 19 tasks

**Key accomplishments:**

- Aligned the shared Req/Mint/hpax floor across root and all path consumers while preserving public Meilisearch request, error, header, filter, and telemetry behavior.
- Remediated the legacy Phoenix/Ecto graph with real persistence, migration, Bandit endpoint, detached resolution, and live-stack evidence.
- Remediated standalone ScrypathOps and proved the production-selected `Swoosh.ApiClient.Req` contract without relying on ecommerce.
- Remediated the mounted ecommerce graph and added a hermetic Docker lifecycle for service preparation, both asset builds, focused Playwright proof, diagnostics, and cleanup.
- Made `ecommerce-mounted-smoke` a strict required `main` context and confirmed repeated clean-run success on GitHub Actions.

**Milestone audit:** Passed — 10/10 requirements, 4/4 phases, 8/8 integrations, 6/6 flows, and 4/4 Nyquist validations; see `milestones/v1.36-MILESTONE-AUDIT.md`.

**Stats:** 95 files changed, 10,473 insertions, 176 deletions across 88 commits from 2026-08-21 to 2026-08-25.

**Git range:** `04d5efc` → `1cc6057`

**Archives:** `milestones/v1.36-ROADMAP.md`, `milestones/v1.36-REQUIREMENTS.md`, `milestones/v1.36-MILESTONE-AUDIT.md`, `milestones/v1.36-phases/`

**What's next:** No active milestone. Keep the green-main release train idle until concrete maintenance, adopter, bug, proof-drift, or strategic evidence authorizes work.

---

## v1.35 Brand System & Logo Identity (Shipped: 2026-06-24; Archived: 2026-07-11)

**Phases completed:** 7 conceptual phases (137-143), direct completion in commit `fcb8fc7`

**Key accomplishments:**

- Shipped the final **scry/path** identity: Familjen Grotesk wordmark with a weight-matched copper `/` path separator and an `s/p` monogram for favicon/avatar use.
- Replaced caged AI-generic logos with transparent, cage-free SVG assets and explicit usage rules.
- Delivered a self-contained `brandbook/` package with HTML brand book, examples, notes, tokens, subset woff2 fonts, OFL licenses, and accessibility checks.
- Adopted the identity across root README, ScrypathOps logo/favicon/layout, website brand mark, and OG image.
- Preserved the Phase 97 runtime scope guard; no search runtime breadth or public API surface was added.

**Milestone audit:** Passed for direct-completion archive - 7/7 requirements complete by committed evidence; see `milestones/v1.35-MILESTONE-AUDIT.md`.

**Known deferred items at close:** raster favicon set if a target surface later needs it, HexDocs logo/theming adoption, and optional motion-logo exploration. None are blockers.

**Archives:** `milestones/v1.35-ROADMAP.md`, `milestones/v1.35-REQUIREMENTS.md`, `milestones/v1.35-MILESTONE-AUDIT.md`

**Git commit:** `fcb8fc7` (`feat(brand): v1.35 brand system & scry/path logo + adoption`)

**Direct-completion note:** phases 138-143 intentionally have no phase directories or PLAN/SUMMARY files. Do not reopen or synthesize them.

**What's next:** Preserve the idle release train unless maintenance, support truth, proof drift, production bug evidence, outside-adopter evidence, or an explicit strategic wedge justifies new scope.

---

## v1.34 Both-Themes Perfection - Dark Signature + AA Gate (Shipped: 2026-06-29; Archived: 2026-07-11)

**Phases completed:** 9 phases (128-136), 27 plans

**Key accomplishments:**

- Promoted WCAG AA from review concern to hard gate with a fast token-pair checker, browser axe matrix, and AAA advisory reporting across light, dark, and system-dark.
- Repaired dark elevation with a true four-step midnight surface ramp while preserving light-theme parity through scoped tokens and proof gates.
- Added restrained dark ambient depth, quiet violet glow, copper accents, and purposeful path motion without expanding runtime scope or visual noise.
- Brought Search, Sync/Drift, Playbooks, and shell chrome to dual-theme quality with focused browser proof for depth, focus, flash, palette, theme toggle, and motion.
- Closed DUALVERIFY-01 with source-backed automated proof, a checksumed 40-shot screenshot matrix, v1.33-to-v1.34 before/after gallery, clean code review, and approved Human UAT.

**Milestone audit:** Passed - 10/10 requirements, 9/9 phases, all required gates green; see `milestones/v1.34-MILESTONE-AUDIT.md`.

**Known deferred items at close:** 1 pending nonblocking TODO; see `STATE.md` Deferred Items. The open-artifact audit also reported Phase 134 and Phase 136 UAT files as gaps, but both files are `passed` with zero pending scenarios and zero blockers.

**Archives:** `milestones/v1.34-ROADMAP.md`, `milestones/v1.34-REQUIREMENTS.md`, `milestones/v1.34-MILESTONE-AUDIT.md` · **Git tag:** `v1.34` (planning milestone marker)

**Git range:** `a1a902b` -> `f898ac6`

**What's next:** Superseded by the v1.35 archive above. Preserve the idle release train unless maintenance, support truth, proof drift, production bug evidence, outside-adopter evidence, or an explicit strategic wedge justifies new scope.

---

## v1.33 Admin UI Insane Polish (Shipped: 2026-06-03)

**Phases completed:** 9 phases (119-127), 9 plans

**Key accomplishments:**

- Task-first information architecture: nav groups renamed Triage→Recover / Probes→Explore (lockstep with the nav-contract test), inter-screen threading, and a trimmed Control Room front-door (violet monoline icons, ⌘K hint, orientation link).
- Design-system tightening for compounding reuse: completed status-tone set + `--ease-ops-exit`, raw Tailwind-step leak sweep, `ops_notice`/`ops_status` consolidation, shared `ops_loading` primitive, hover/press parity — `DESIGN-TOKENS.md` kept in lockstep.
- Restrained micro-animation ("elevate within reserved"): enter/exit easing asymmetry, one coordinated page-wide verdict tone-settle, crisp row press — all reduced-motion-safe; spring/bounce/count-ups rejected.
- Per-screen polish: Posture mobile table + worst-first sort (B1), Sync/Drift `:wide` width + preflight (B6), Search loading + zero-results, Playbooks workspace clarity; unified trust verdict + mobile header-nav collapse.
- Screenshot-driven proof: four named seed scenarios (all_green/degraded/incident/empty) + a 40-shot theme×viewport×state matrix; a 47-finding per-touchpoint audit backlog.

**Milestone audit:** Passed (tech_debt) — 12/12 requirements, 9/9 phases; live admin Playwright smoke green in CI (`phase105-e2e`); see `milestones/v1.33-MILESTONE-AUDIT.md`.

**Archives:** `milestones/v1.33-ROADMAP.md`, `milestones/v1.33-REQUIREMENTS.md`, `milestones/v1.33-MILESTONE-AUDIT.md`, `milestones/v1.33-phases/`

---

## v1.32 Admin UI/UX Design System Cleanup (Shipped: 2026-06-01)

**Phases completed:** 3 phases, 3 plans, 10 tasks

**Key accomplishments:**

- Shared Phoenix LiveView OPSUI primitives now drive stable operator notices, actions, metrics, empty states, tables, schema controls, toolbars, code blocks, and modal shells across the admin screens.
- The ScrypathOps admin screens now apply the quiet ops console system consistently while preserving posture-first operator triage and bounded operational honesty.

**Milestone audit:** Passed — 8/8 requirements, 3/3 phases, 5/5 integration flows, 4/4 E2E flows; see `milestones/v1.32-MILESTONE-AUDIT.md`.

**Archives:** `milestones/v1.32-ROADMAP.md`, `milestones/v1.32-REQUIREMENTS.md`, `milestones/v1.32-MILESTONE-AUDIT.md`, `milestones/v1.32-phases/`

---

## v1.31 Adoption Evidence Demo Hardening (UAT Passed: 2026-06-01)

**Phases:** 3 phases planned, 3 complete; maintainer UAT passed

**Scope:** Bounded proof and demo DX hardening. This is not a runtime product-surface expansion.

**Completed so far:**

- Realistic e-commerce demo browser evidence now covers storefront search/faceting, tenant isolation, related category propagation, delete visibility, zero-results behavior, operator failed-sync triage, and zero-downtime swap.
- Demo Docker/dev DX now supports cleaner build context, dependency layering, and bind-mounted iteration through `compose.dev.yaml`.
- Docs and evidence summaries now make the demo easier to start, inspect, and understand while preserving advisory CI posture.
- Ops UI gained active navigation state and clearer retry/swap action context for first-time local evaluation.
- Maintainer UAT passed locally on 2026-06-01 and directly led into the bounded v1.32 admin UI cleanup wedge.

**Next:** archive v1.31 when closing the planning batch.

---

## v1.30 Release Trust and Evidence Maintenance (Shipped: 2026-06-01)

**Phases completed:** 4 phases, 11 plans, 20 tasks

**Key accomplishments:**

- Semantic release-source agreement checks plus artifact-first package denylist proof harden the auth-free `verify.phase11` gate.
- Reinstated historical Phase 97 contract and scope-guard authorities at the canonical archive path required by docs-contract and planning pointers.
- Canonical and recovery publish workflows now share one enforced ordered proof chain, with docs/tests aligned to the same release-truth contract.
- Support and evidence routing now points to one compatibility authority and one outside-adopter intake vocabulary.
- Phase 110 support and intake routing is pinned by a focused service-free contract inside `mix verify.adopter`.
- Hardened `phase105-e2e` as an advisory evidence lane by adding structured run manifests, stage events, and bounded failure triage artifacts for promotion-readiness review.
- Frozen advisory-versus-required CI policy for `phase105-e2e` with explicit promotion thresholds and deterministic trust-lane drift checks.
- Published a single canonical scope/reopen policy guide and routed README/support/intake scope pressure to that authority with ExDoc navigation wiring.
- Guide map, sync semantics, operator support, and JTBD docs now share one scope-policy authority and the exact three-trigger reopen rule.
- Website route pages now use the fixed Ecto-native claim envelope, explicit README/scope-policy authority links, and concise visibility/scope truth without becoming a second docs system.
- Focused contract proof now enforces public-claim envelope and website route-map boundaries through a standalone `mix verify.phase112` command.

**Milestone audit:** Tech debt accepted — 10/10 requirements, 4/4 phases, 5/5 flows; see `milestones/v1.30-MILESTONE-AUDIT.md`.

**Archives:** `milestones/v1.30-ROADMAP.md`, `milestones/v1.30-REQUIREMENTS.md`, `milestones/v1.30-MILESTONE-AUDIT.md`

---

## v1.29 Contract Repair and Proof Hardening (Shipped: 2026-05-31)

**Phases completed:** 3 phases, 3 plans, 9 tasks

**Key accomplishments:**

- Ordinary `use Scrypath, fan_outs:` reflection is now contract-locked and proven consumable by both inline and Oban related-sync paths via a focused phase gate.
- The e-commerce readiness probe now preserves tenant scope while adding category filtering, with a fast service-free `mix verify.phase107` guard proving the exact query filter contract.
- v1.29 truth surfaces now describe the repaired fan-out contract, preserve advisory browser proof posture, and return Scrypath to maintenance-and-evidence mode.

**Milestone audit:** Passed — 4/4 requirements, 3/3 phases, 3/3 integration flows; see `milestones/v1.29-MILESTONE-AUDIT.md`.

**Archives:** `milestones/v1.29-ROADMAP.md`, `milestones/v1.29-REQUIREMENTS.md`, `milestones/v1.29-MILESTONE-AUDIT.md`

---

## v1.28 Realistic Demo App & Admin UI Proof (Shipped: 2026-05-31)

**Phases completed:** 4 phases, 15 plans, 18 tasks

**Key accomplishments:**

- Phoenix Ecto SQL Sandbox configured for concurrent tests with a protected E2E seeding endpoint.
- Playwright harness scaffolded in the example app with deterministic dev/test E2E contracts and bounded readiness helpers.
- Deterministic Playwright coverage now proves storefront search/faceting and related category propagation through Scrypath, Oban, and Meilisearch.
- Operator failed-sync triage is now proven through a scenario-scoped harness, stable backend operator-state contract, and mounted `/admin/search/failed-sync` Playwright flow.
- Zero-downtime swap browser proof and an advisory real-services `phase105-e2e` CI lane are now in place with explicit health checks and failure artifacts.

**Milestone audit:** Tech debt only — 15/15 requirements, 4/4 phases, 4/4 flows; see `milestones/v1.28-MILESTONE-AUDIT.md`.

**Archives:** `milestones/v1.28-ROADMAP.md`, `milestones/v1.28-REQUIREMENTS.md`, `milestones/v1.28-MILESTONE-AUDIT.md` · **Git tag:** `v1.28` (planning milestone marker)

---

## v1.27 Adopter Contract Hardening (Shipped + archived: 2026-05-30)

**Phases completed:** **5** (**97-101**), **16** plans, **14** requirements (**TRUTH-01**-**TRUTH-03**, **SCOPE-01**, **PROOF-01**-**PROOF-03**, **SUP-01**-**SUP-02**, **TEST-01**-**TEST-03**, **GATE-01**-**GATE-02**)

**Key accomplishments:**

- Enforced a canonical SCOPE-01 guard to block runtime feature expansion and bind reopen policy to explicit evidence.
- Reconciled fast/live proof boundaries and install/release truth wording across README, CONTRIBUTING, and support guides.
- Created required contract-trust CI coverage and a dedicated compatibility-truth lane without widening required check boundaries.
- Formalized outside-adopter intake classes with mandatory evidence and deterministic triage mappings.

**Archives:** `milestones/v1.27-ROADMAP.md`, `milestones/v1.27-REQUIREMENTS.md`

---

## v1.26 Facet Value Vocabulary Search (Shipped + archived: 2026-05-26)

**Phases completed:** **2** (**95–96**), **3** plans, **7** requirements (**FACET-UX-01**–**FACET-UX-03**, **DOC-01**–**DOC-02**, **TEST-01**–**TEST-02**)

**Hex:** **`scrypath 0.3.6`** on Hex at close; **in-repo milestone close only** — no dedicated Hex bump claimed for this planning milestone.

**Key accomplishments:**

- `Scrypath.search_facet_values/4` first-class function and `Scrypath.FacetSearchResult` struct for idiomatic high-cardinality facet search — **Phase 95**
- Automatic index aliasing and Meilisearch v1.3+ payload structuring for `/facet-search` endpoint — **Phase 95**
- Enhanced ExDoc documentation with concrete LiveView type-ahead examples — **Phase 96**
- `mix verify.phase96` hermetic gate covering all new facet-UX surfaces — **Phase 96**

**Milestone audit:** ✅ Passed — 7/7 requirements, 2/2 phases, 4/4 integration points, 2/2 E2E flows — see `milestones/v1.26-MILESTONE-AUDIT.md`

**Archives:** `milestones/v1.26-ROADMAP.md`, `milestones/v1.26-REQUIREMENTS.md`, `milestones/v1.26-MILESTONE-AUDIT.md` · **Git tag:** `v1.26` (planning milestone marker)

---

## v1.25 Tenant-Safe Search Access (Shipped + archived: 2026-05-26)

**Phases completed:** **3** (**92–94**), **5** requirements (**TNNT-01**–**TNNT-05**)

**Hex:** **`scrypath 0.3.6`** on Hex at close; **in-repo milestone close only** — no dedicated Hex bump claimed for this planning milestone.

**Key accomplishments:**

- Canonical Multitenancy Guide (`guides/multitenancy.md`) covering shared-index model and filter merge order warnings — **Phase 92**
- `tenant_field:` schema declaration and `schema_capabilities/1` reflection — **Phase 92 & 93**
- `tenant_scope:` hard filter injection on `Scrypath.search/3` to prevent silent data-leak footguns — **Phase 93**
- `mix verify.phase94` hermetic gate covering all tenant-safety surfaces — **Phase 94**

**Milestone audit:** ✅ Passed — 5/5 requirements, 3/3 phases, 5/5 integration points, 2/2 E2E flows — see `milestones/v1.25-MILESTONE-AUDIT.md`

**Archives:** `milestones/v1.25-ROADMAP.md`, `milestones/v1.25-REQUIREMENTS.md`, `milestones/v1.25-MILESTONE-AUDIT.md` · **Git tag:** `v1.25` (planning milestone marker)

---

## v1.24 Related-Data and Dependency Propagation (Shipped + archived: 2026-05-25)

**Phases completed:** **3** (**89–91**), **9** plans, **7** requirements (**DATA-01**–**DATA-03**, **EXEC-01**–**EXEC-02**, **TEST-01**–**TEST-02**)

**Hex:** **`scrypath 0.3.6`** on Hex at close; **in-repo milestone close only** — no dedicated Hex bump claimed for this planning milestone.

**Key accomplishments:**

- `Scrypath.sync_related/3` public API with `fan_outs:` metadata validation, inline execution mode, and `RelatedWorker.enqueue/4` for Oban fan-out — eliminating the prior "temporary workaround" pattern — **Phase 89**
- `RelatedWorker.perform/1` actionable error decision matrix: HTTP 4xx → `{:cancel, _}` (permanent), 5xx/generic → `{:error, _}` (transient retry), invalid args → `{:cancel, {:invalid_job, reason}}`; full test coverage for every branch — **Phase 90**
- `guides/related-data-and-reindexing.md` rewritten with `sync_related/3` as canonical; inline vs Oban mapped to blast radius + latency; `mix verify.phase91` hermetic gate (73 tests, 0 failures); Phoenix example with Author/Post fan-out smoke tests (inline + Oban) — **Phase 91**

**Milestone audit:** ✅ Passed — 7/7 requirements, 3/3 phases, 12/12 cross-phase connections, 3/3 E2E flows — see `milestones/v1.24-MILESTONE-AUDIT.md`

**Archives:** `milestones/v1.24-ROADMAP.md`, `milestones/v1.24-REQUIREMENTS.md`, `milestones/v1.24-MILESTONE-AUDIT.md` · **Git tag:** `v1.24` (planning milestone marker)

---

## v1.23 Outside-Adopter Evidence And Support-Truth Reconciliation (Shipped + archived: 2026-05-24)

**Phases completed:** **3** (**86–88**), **8** requirements (**TRUTH-01**–**TRUTH-03**, **ADOPT-01**–**ADOPT-03**, **FIX-01**–**FIX-02**)

**Hex:** **`scrypath 0.3.6`** on Hex at close; **in-repo milestone close only** — no dedicated Hex bump claimed for this planning milestone.

**Key accomplishments:**

- Support truth and proof surfaces reconciled to ensure README, CONTRIBUTING, guides, and proof paths match the current tree truth without relying on removed docs or stale claims — **Phase 86**
- Real outside-adopter intake path refreshed and reviewed against evidence; repo clone boundaries, example assumptions, and support scope for the core library explicitly established — **Phase 87**
- Evidence-backed papercuts fixed with regression guards; rolled the active milestone out with a locked verdict (related-data propagation is the next major product wedge) — **Phase 88**

**Pre-close audit:** Passed via `verify-before-complete` principles (no formal `v1.23-MILESTONE-AUDIT.md` produced since it was an evidence/reconciliation sprint).

**Automation note:** `gsd-sdk query milestone.complete` remained unavailable for this repo, so the `v1.23-*` archive files and rolling planning updates were completed manually.

**Archives:** `milestones/v1.23-ROADMAP.md`, `milestones/v1.23-REQUIREMENTS.md` · **Git tag:** `v1.23` (planning milestone marker)

---

## v1.22 Composition And Real-App Depth (Shipped + archived: 2026-05-24)

**Phases completed:** **3** (**83–85**), **12** requirements (**CMP-01**–**CMP-04**, **META-01**–**META-03**, **MSCH-01**–**MSCH-02**, **DOC-01**, **DOC-02**, **VRFY-01**)

**Hex:** **`scrypath 0.3.6`** on Hex at close; **in-repo milestone close only** — no dedicated Hex bump claimed for this planning milestone.

**Key accomplishments:**

- Public `Scrypath.Composition` plain-data seam with deterministic preset/scope merging, explicit fixed conflicts, stable visibility buckets, and a focused `mix verify.phase83` contract gate — **Phase 83**
- Declaration-backed `Scrypath.Metadata` capability/reflection surface plus `compose_many/2` lowering over the existing `search_many/2` tuple/shared-option contract — **Phase 84**
- One canonical real-app composition guide, aligned single-schema and multi-schema proof guides, and a focused `mix verify.phase85` drift gate for the public story — **Phase 85**

**Pre-close audit:** **`milestones/v1.22-MILESTONE-AUDIT.md`** (**`passed`** — `requirements: 12/12`, `phases: 3/3`, `integration: 4/4`, `flows: 3/3`, `nyquist: compliant`).

**Automation note:** `gsd-sdk query milestone.complete` remained unavailable for this repo, so the `v1.22-*` archive trio and rolling planning updates were completed manually.

**Archives:** `milestones/v1.22-ROADMAP.md`, `milestones/v1.22-REQUIREMENTS.md`, `milestones/v1.22-MILESTONE-AUDIT.md` · **Git tag:** `v1.22` (planning milestone marker)

---

## v1.21 Query Toolkit And Phoenix Edge Helpers (Shipped + archived: 2026-05-23)

**Phases completed:** **3** (**80–82**), **8** requirements (**QTK-01**–**QTK-04**, **PHX-01**–**PHX-02**, **DOC-01**, **VRFY-01**)

**Hex:** **`scrypath 0.3.6`** on Hex at close; **in-repo milestone close only** — no dedicated Hex bump claimed for this planning milestone.

**Key accomplishments:**

- Public `Scrypath.QueryParams` plain-data contract plus runtime and Meilisearch payload parity over the canonical `Scrypath.search/3` path, without exposing internal query structs or creating a second runtime — **Phase 80**
- One-time request-edge normalization, structured field-scoped errors, and optional pure `Scrypath.Phoenix` wrappers for controller, URL, form, and LiveView flows while keeping contexts canonical — **Phase 81**
- One canonical request-edge guide, Phoenix-guide rewrites, example/runbook alignment, and a focused `mix verify.phase82` drift gate wired into CI and contributor guidance — **Phase 82**

**Pre-close audit:** **`milestones/v1.21-MILESTONE-AUDIT.md`** (**`passed`** — `requirements: 8/8`, `phases: 3/3`, `integration: 8/8`, `flows: 3/3`, `nyquist: compliant`).

**Automation note:** `gsd-sdk query milestone.complete` remained unavailable for this repo, so the `v1.21-*` archive trio and rolling planning updates were completed manually.

**Archives:** `milestones/v1.21-ROADMAP.md`, `milestones/v1.21-REQUIREMENTS.md`, `milestones/v1.21-MILESTONE-AUDIT.md` · **Git tag:** `v1.21` (planning milestone marker)

---

## v1.20 Search Module Foundation (Shipped + archived: 2026-05-08)

Historical note: the `v1.20` archive records milestone-close `Scrypath.SearchModule` claims, but the current checked-out branch tip does not expose that layer, its guide, or its tests. Archive-correction was finalized on 2026-05-27: treat the bullets below as archive history, not present-day shipped surface.

Decision tracker: `.planning/todos/search-module-archive-code-drift.md` (resolved).

**Phases completed:** **3** (**77–79**), **8** requirements (**SMOD-01**–**SMOD-08**)

**Hex:** **`scrypath 0.3.6`** on Hex at close; **in-repo milestone close only** — no dedicated Hex bump claimed for this planning milestone.

**Key accomplishments:**

- The archive records a context-owned `Scrypath.SearchModule` declaration layer with `search/2`, `search!/2`, and `search_args/2` over the existing `Scrypath.search/3` runtime, while keeping schemas metadata-only and merge precedence explicit (**SMOD-01**–**SMOD-03**) — **Phase 77**
- The archive records browser-shaped param normalization for text, filters, sort, page, facets, and facet filters, with structured `Scrypath.SearchModule.ParamError` entries (**SMOD-04**–**SMOD-06**) — **Phase 78**
- The archive records one canonical search-module guide, README / overview / moduledoc / Phoenix guide routing, and bounded doc-contract plus thin-parity regression coverage (**SMOD-07**, **SMOD-08**) — **Phase 79**

**Pre-close audit:** **`milestones/v1.20-MILESTONE-AUDIT.md`** (**`passed`** — `requirements: 8/8`, `phases: 3/3`, `integration: 8/8`, `flows: 4/4`, `nyquist: compliant`).

**Automation note:** `gsd-sdk query milestone.complete` remained unavailable for this repo, so the `v1.20-*` archive trio and rolling planning updates were completed manually.

**Archives:** `milestones/v1.20-ROADMAP.md`, `milestones/v1.20-REQUIREMENTS.md`, `milestones/v1.20-MILESTONE-AUDIT.md` · **Git tag:** `v1.20` (planning milestone marker)

---

## v1.18 Sigra integration (Shipped + archived: 2026-04-27)

**Phases completed:** **3** (**71–73**), **10** requirements (**SIGRA-01**–**SIGRA-10**)

**Hex:** **`scrypath 0.3.4`** on Hex; **in-repo only** — `scrypath_ops` is path-loaded and not Hex-published. **No Hex bump claimed for this planning milestone.**

**Key accomplishments:**

- Optional Sigra dependency boundary, auth allowlist, compile guards, operator context contract, mount hook, and sensitive-action gate in Phase 71 (**SIGRA-01**–**SIGRA-05**, **SIGRA-07**, **SIGRA-08**).
- Four sensitive OPSUI LiveView handlers wired through `gate_sensitive_action/3` while preserving the ungated async playbook paths in Phase 72 (**SIGRA-06**).
- Canonical Sigra guide, working Phoenix example, and CI smoke proof in Phase 73 (**SIGRA-09**, **SIGRA-10**).

**Pre-close audit:** **`milestones/v1.18-MILESTONE-AUDIT.md`** (**`passed`** — `requirements: 10/10`, `phases: 3/3`, `integration: 3/3`, `flows: 4/4`).

**Automation note:** `gsd-sdk query milestone.complete` remained unavailable for this close path, so the `v1.18-*` archive trio and rolling planning updates were completed manually.

**Archives:** `milestones/v1.18-ROADMAP.md`, `milestones/v1.18-REQUIREMENTS.md`, `milestones/v1.18-MILESTONE-AUDIT.md` · **Git tag:** `v1.18` (planning milestone marker)

---

## v1.17 Integration confidence & adopter proof (Shipped + archived: 2026-04-23)

**Phases completed:** **3** (**68–70**), **6** requirements (**INTG-01**–**INTG-06**)

**Hex:** **`scrypath 0.3.4`** on Hex; **in-repo readiness checkpoint; Hex publish tracked separately** — no dedicated Hex bump claimed for this planning milestone.

**Key accomplishments:**

- Canonical Phoenix adopter proof: **`examples/phoenix_meilisearch/`** covers **`:inline`**, **`:manual`**, and **`:oban`** plus the support / compatibility contract, with bounded docs-contract coverage so README / CONTRIBUTING / guides / example wayfinding cannot drift (**INTG-01**, **INTG-03**, **INTG-04**) — **Phase 68**
- Maintainer-facing **`mix verify.adopter`** spine with documented fast-vs-live modes, README / CONTRIBUTING / example README / docs contracts / CI all aligned to it (**INTG-02**) — **Phase 69**
- Exactly three bounded adopter-friction papercuts closed with regression / contract / example assertions, plus rolling planning truth and frozen **`v1.17-*`** archive trio with an explicit *outside-integration-feedback-next* verdict (**INTG-05**, **INTG-06**) — **Phase 70**

**Pre-close audit:** **`milestones/v1.17-MILESTONE-AUDIT.md`** (**`passed`** — `requirements: 6/6`, `phases: 3/3`, `integration: 4/4`, `flows: 4/4`, `nyquist: compliant`, `outside_feedback_next: true`).

**Automation note:** **`gsd-sdk query milestone.complete`** remained unavailable for this repo, so **`milestones/v1.17-*`** and rolling-file updates were completed manually.

**Archives:** `milestones/v1.17-ROADMAP.md`, `milestones/v1.17-REQUIREMENTS.md`, `milestones/v1.17-MILESTONE-AUDIT.md` · **Git tag:** `v1.17` (planning milestone marker)

---

## v1.16 Playbook execution & operator honesty (Shipped + archived: 2026-04-22)

**Phases completed:** **3** (**65–67**), **6** requirements (**OPS3-01**–**OPS3-06**)

**Hex:** **`scrypath 0.3.4`** on Hex; **in-repo milestone; Hex publish tracked separately** — no dedicated Hex bump claimed for this planning milestone.

**Key accomplishments:**

- Explicit saved-playbook run lifecycle plus structured failure surfaces with canonical doc links (**OPS3-01**, **OPS3-02**) — **Phase 65**
- Runner/library contract parity, raw-reason preservation, and representative regression coverage (**OPS3-03**) — **Phase 66**
- Bounded execution/doc contracts, canonical JTBD fixtures, and truthful `v1.16-*` milestone bookkeeping (**OPS3-04**–**OPS3-06**) — **Phase 67**

**Pre-close audit:** **`milestones/v1.16-MILESTONE-AUDIT.md`** (**`passed`**).

**Automation note:** **`gsd-sdk query milestone.complete`** remains unavailable for this repo, so **`milestones/v1.16-*`** and rolling-file updates were completed manually.

**Archives:** `milestones/v1.16-ROADMAP.md`, `milestones/v1.16-REQUIREMENTS.md`, `milestones/v1.16-MILESTONE-AUDIT.md` · **Git tag:** `v1.16` (planning milestone marker)

---

## v1.15 OPSUI second slice (Shipped + archived: 2026-04-22)

**Phases completed:** **3** (**62–64**), **8** requirements (**OPS2-01**–**OPS2-08**)

**Hex:** **`scrypath 0.3.4`** (matches root **`mix.exs`** **`@version`** at close); **in-repo milestone; Hex publish tracked separately** — no dedicated Hex bump claimed for this planning milestone.

**Key accomplishments:**

- Playground → playbook capture, catalog rename/duplicate/metadata (**OPS2-01**–**OPS2-03**) — **Phase 62**
- Team workspace authority, **`mix scrypath_ops.playbooks.validate`**, examples + security posture (**OPS2-04**, **OPS2-07**) — **Phase 63**
- **`operator-ia.md`** persistence pointers, **`mix verify.opsui`** + doc contracts including **`mix scrypath_ops.playbooks.validate`**, **`guides/meilisearch-operations.md`** restoration, frozen **`v1.15-*`** trio (**OPS2-05**, **OPS2-06**, **OPS2-08**) — **Phase 64**

**Pre-close audit:** **`milestones/v1.15-MILESTONE-AUDIT.md`** (**`passed`**).

**Automation note:** **`gsd-sdk query milestone.complete`** failed again (**`version required for phases archive`**), so **`milestones/v1.15-*`**, **`ROADMAP`** collapse, and rolling **`REQUIREMENTS.md`** updates were **manual** (same pattern as **v1.10–v1.14**).

**Archives:** `milestones/v1.15-ROADMAP.md`, `milestones/v1.15-REQUIREMENTS.md`, `milestones/v1.15-MILESTONE-AUDIT.md` · **Git tag:** `v1.15` (planning milestone marker)

---

## v1.14 Library QoL and operator playbooks (Shipped + archived: 2026-04-22)

**Phases completed:** **5** (**57–61**), **10** requirements (**EVID-01**, **LIB-01**–**LIB-03**, **OPS-PB-01**–**OPS-PB-05**, **SHIP-01**)

**Hex:** **`scrypath 0.3.4`** (B1 QoL + **`scrypath_ops`** playbooks in-repo; no mandated Hex bump for this planning milestone)

**Key accomplishments:**

- **EVID-01** frozen B1 evidence ledger + contributor gates (**PR template**, **CODEOWNERS**) — **Phase 57**
- **`Scrypath.Errors`** + doc hops + **`Query`** boundary clarity + **`docs_contract_test`** anchors — **LIB-01**–**LIB-03** / **Phase 58**
- **`ScrypathOps.Playbook.V1`** + **`playbook-schema-v1.md`** + portable JSON export/import — **OPS-PB-01**, **OPS-PB-03** / **Phase 59**
- **`/ops/playbooks`** LiveView + **`Playbook.Store`** / **`Runner`** + **`SCRYPATH_OPS_PLAYBOOK_DIR`** + IA contract — **OPS-PB-02**, **OPS-PB-04** / **Phase 60**
- Stub-backed **`PlaybookLive`** save/list/load/run tests + **`mix verify.opsui`** + **SHIP-01** alignment — **OPS-PB-05**, **SHIP-01** / **Phase 61**

**Pre-close audit:** **`audit-open`** cleared at milestone close. Formal milestone audit: **`milestones/v1.14-MILESTONE-AUDIT.md`** (**`tech_debt`** — traceability / copy / Nyquist hygiene; see audit YAML for residual items).

**Automation note:** **`gsd-sdk query milestone.complete`** failed again (**`version required for phases archive`**), so **`milestones/v1.14-*`**, **`ROADMAP`** collapse, and **`git rm` REQUIREMENTS** were **manual** (same pattern as **v1.10–v1.13**).

**Archives:** `milestones/v1.14-ROADMAP.md`, `milestones/v1.14-REQUIREMENTS.md`, `milestones/v1.14-MILESTONE-AUDIT.md` · **Git tag:** `v1.14` (planning milestone marker)

---

## v1.13 Public polish & narrative coherence (Shipped + archived: 2026-04-22)

**Phases completed:** **3** (**54–56**), **5** requirements (**POLISH-01**–**POLISH-05**)

**Hex:** **`scrypath 0.3.4`** on Hex at close; root **`mix.exs`** **`@version`** matches. **No** new Hex publish required for this planning milestone.

**Key accomplishments:**

- **`guides/per-query-tuning-pipeline.md`** — product/API language; no internal “Phase N” identifiers in **`guides/`** prose — **POLISH-01**, **POLISH-05**
- Planning + **README** version narrative aligned to **0.3.4** / **hex.pm** — **POLISH-02**
- **`AGENTS.md`** contributor-first workflow; **`milestone-candidates.md`** refreshed (**Tier A** marked shipped, **B1** next) — **POLISH-03**, **POLISH-04**

**Pre-close audit:** **`audit-open`** cleared at milestone close. No formal **`milestones/v1.13-MILESTONE-AUDIT.md`**.

**Archives:** `milestones/v1.13-ROADMAP.md`, `milestones/v1.13-REQUIREMENTS.md` · **Git tag:** `v1.13` (planning milestone marker)

**Automation note:** **`gsd-sdk query milestone.complete`** failed again (**`version required for phases archive`**), so **`milestones/v1.13-*`**, **`ROADMAP`** collapse, and **`git rm` REQUIREMENTS** were **manual** (same pattern as **v1.10–v1.12**).

---

## v1.12 Developer onboarding & first-hour QoL (Shipped + archived: 2026-04-21)

**Phases completed:** 3 phases (**51–53**), **9** plans

**Hex:** **`scrypath 0.3.3`** (onboarding + contributor **`mix verify.opsui`** spine in-repo; no mandated Hex bump in this planning milestone)

**Key accomplishments:**

- README / **`guides/golden-path.md`** / **CONTRIBUTING** / example + CI wiring locked with **`docs_contract_test`** — **ONBD-01**..**ONBD-03**
- Actionable **`{:error, _}`** surfaces, **`guides/common-mistakes.md`**, **`Scrypath`** lobby **`@moduledoc`** and **`mix scrypath.*`** read-next links — **ONBD-04**..**ONBD-06**
- Root **`mix verify.opsui`** with README / **CONTRIBUTING** / CI contract coverage — **VRFY-03**, **VRFY-04**

**Pre-close audit:** **`audit-open`** cleared after adding canonical **`SUMMARY.md`** under each legacy **`.planning/quick/`** task directory (scanner expected **`SUMMARY.md`**; completed work lived in **`260416-*-SUMMARY.md`**). No formal **`milestones/v1.12-MILESTONE-AUDIT.md`**.

**Archives:** `milestones/v1.12-ROADMAP.md`, `milestones/v1.12-REQUIREMENTS.md` · **Git tag:** `v1.12` (planning milestone marker)

---

## v1.11 Operator shell polish and JTBD verification (Shipped + archived: 2026-04-21)

**Phases completed:** 3 phases (**48–50**), **11** plans

**Hex:** **`scrypath 0.3.3`** (polish in-repo **`scrypath_ops`**; no mandated Hex bump in this planning milestone)

**Key accomplishments:**

- **`operator-ia.md`** ↔ **`router.ex`** nav contract (**`mix scrypath_ops.check_nav_contract`**, **`operator_ia_contract_test`**) — **OPSUX-01**
- Posture **JTBD** clarity with bounded **next checks** list — **OPSUX-02**
- Shared **`/ops`** page scaffold, **system/light/dark** coherence, Phoenix **`ops_shell_contract_test`** — **OPSUX-03**–**OPSUX-05**
- Accessibility DOM contracts + **`mix scrypath_ops.opsui.test_a11y`** focused slice — **OPSUX-06**, **OPSUX-07**

**Known deferred items at close:** **`audit-open`** reported **2** missing quick-task stubs — **acknowledged** at close — see **`STATE.md`** § **Deferred Items** (**Acknowledged at v1.11 milestone close**). No formal **`milestones/v1.11-MILESTONE-AUDIT.md`**.

**Archives:** `milestones/v1.11-ROADMAP.md`, `milestones/v1.11-REQUIREMENTS.md` · **Git tag:** `v1.11` (planning milestone marker)

---

## v1.10 Operator admin UI (OPSUI) (Shipped + archived: 2026-04-21)

**Phases completed:** 4 phases (**44–47**), **14** plans

**Hex:** **`scrypath 0.3.3`** (OPSUI ships as the in-repo **`scrypath_ops`** Phoenix app; no mandated Hex bump in this planning milestone)

**Key accomplishments:**

- **`scrypath_ops`** as optional operator surface with **`operator-ia.md`** personas/JTBD, nav order, and maintainer boot/run docs — **OPSUI-06**..**OPSUI-09**
- Prod **`OPSUI_AUTH_MODE`** fail-closed boot guard, **`SECURITY.md`**, and config contract tests — **OPSUI-08**
- LiveView posture landing, **`failed_sync_work/2`**-honest triage, read-only sync/drift with operator-doc and Mix links — **OPSUI-01**..**OPSUI-03**
- Bounded search playground + **`SearchPlaygroundStubAdapter`**, federation-honest multi-search inspector (merge trace, weights, partial failures, **`:all`**) — **OPSUI-04**, **OPSUI-05**
- **`LiveViewTest`** + **`operator_ia_contract_test`** / auth boot pins and CI wiring so OPSUI cannot drift silently — **OPSUI-10**

**Known deferred items at close:** **`audit-open`** reported **2** missing quick-task stubs (same historical rows as **v1.9** close); **acknowledged** at close — see **`STATE.md`** § **Deferred Items** (**Acknowledged at v1.10 milestone close**). No formal **`milestones/v1.10-MILESTONE-AUDIT.md`**.

**Archives:** `milestones/v1.10-ROADMAP.md`, `milestones/v1.10-REQUIREMENTS.md` · **Git tag:** `v1.10` (planning milestone marker)

---

## v1.9 Per-query relevance & tuning pipeline (Shipped + archived: 2026-04-20)

**Phases completed:** 2 phases (**42–43**), **5** plans

**Hex:** **`scrypath 0.3.3`** (per-query pipeline spec + runtime shipped in-repo at archive; no mandated Hex bump in this planning milestone)

**Key accomplishments:**

- Authoritative **`guides/per-query-tuning-pipeline.md`** with **TUNE-PIPE** traceability, discoverability cross-links, **`docs_contract_test`** spine anchors, and public **`Scrypath.search/3`** / **`search_many/2`** `@doc` (**Phase 42**, **TUNE-PIPE-01..04**)
- Allowlisted **`:per_query`** options carried on **`%Scrypath.Query{}`**, Meilisearch JSON projection for ranking-score knobs, telemetry when details are enabled, and regression tests (**Phase 43**, **TUNE-PQ-01**)
- **`search_many/2`** inner-merge semantics for per-query payloads, federation-safe composition, and integration coverage (**Phase 43**, **TUNE-PQ-01**)
- **`mix verify.phase43`** thin composer registered in **`mix.exs`**, **`docs_contract_test`** **`@verify_phase43`** pin, **CI `quality`** step, and **CONTRIBUTING** guidance (**Phase 43**, **TUNE-PQ-02..03**)

**Known deferred items at close:** **`audit-open`** reported **3** rows (Phase 18 UAT listing + two missing quick-task stubs); **acknowledged** at close — see **`STATE.md`** § **Deferred Items**. Post-close ledger: **`milestones/v1.9-MILESTONE-AUDIT.md`** (status **`passed`**).

**Archives:** `milestones/v1.9-ROADMAP.md`, `milestones/v1.9-REQUIREMENTS.md`, `milestones/v1.9-MILESTONE-AUDIT.md` · **Git tag:** `v1.9` (planning milestone marker)

---

## v1.8 Multi-index federation (Shipped + archived: 2026-04-20)

**Phases completed:** 3 phases (**39–41**), **6** plans

**Hex:** **`scrypath 0.3.3`** (federation scoring, `:all` expansion, and doc/contract gates shipped in-repo; no mandated Hex bump in this planning milestone)

**Key accomplishments:**

- Meilisearch-aligned **`federation_weight:`** / **`federationOptions.weight`**, **`merge_hit_order`**, **`MultiSearchResult.merge_projection/1`**, and guide **`## Federation weights`** with tests (**Phase 39**, **FED-01**)
- **`Scrypath.MultiSearch.AllExpansion`** for **`{:all, …}`**, **`global_schemas:`** / env allowlist, cardinality rails, and explicit **`{:invalid_options, {:all_expansion, _}}`** errors (**Phase 40**, **FED-02**)
- **`guides/multi-index-search.md`**, README / golden-path pointers, **`docs_contract_test.exs`** anchors, and **`mix verify.phase41`** in CI (**Phase 41**, **FED-03**)

**Known deferred items at close:** **`audit-open`** reported **3** rows (Phase 18 UAT listing + two missing quick-task stubs); **acknowledged** at close — see **`STATE.md`** §**Deferred Items**. Formal milestone audit added post-close: **`milestones/v1.8-MILESTONE-AUDIT.md`** (status **`tech_debt`**).

**Archives:** `milestones/v1.8-ROADMAP.md`, `milestones/v1.8-REQUIREMENTS.md`, `milestones/v1.8-MILESTONE-AUDIT.md` · **Git tag:** `v1.8` (planning milestone marker)

---

## v1.7 Facet depth and catalog search UX (Shipped + archived: 2026-04-20)

**Phases completed:** 3 phases (**36–38**), **7** plans

**Hex:** **`scrypath 0.3.3`** (facet-depth APIs and verify slices in-repo; no mandated Hex bump in this planning milestone)

**Key accomplishments:**

- Hierarchical facet paths with settings alignment, dotted facet keys in results, **`mix verify.phase36`**, and guide coverage (**Phase 36**, **FACET-01**)
- Disjunctive facet count merge helper, LiveView guide contract, **`mix verify.phase37`** with regression **`mix verify.phase36`** (**Phase 37**, **FACET-02**)
- Public **`search_within_facet/4`**, telemetry metadata, scoped-search guide sections, **`mix verify.phase38`**, README / **`Scrypath`** doc pointers (**Phase 38**, **FACET-03**, **FACET-04**)

**Known deferred items at close:** **`audit-open`** again reported **3** historical rows (Phase 18 UAT listing + two missing quick-task stubs); **acknowledged** at close — see **`STATE.md`** §**Acknowledged at v1.7 milestone close**. Milestone audit status **`tech_debt`** (Nyquist drafts, disjunctive wiring expectations, validation table drift) — see **`milestones/v1.7-MILESTONE-AUDIT.md`**.

**Archives:** `milestones/v1.7-ROADMAP.md`, `milestones/v1.7-REQUIREMENTS.md`, `milestones/v1.7-MILESTONE-AUDIT.md` · **Git tag:** `v1.7` (planning milestone marker)

---

## v1.6 Adoption-grade integration and trust (Shipped + archived: 2026-04-19)

**Phases completed:** 7 phases (29–35), 7 numbered plans (`*-PLAN.md`; phases **30–31** verification-led without separate plan directories)

**Hex:** **`scrypath 0.3.3`** (no new package version in this planning milestone; docs, proof, and verification clarity)

**Key accomplishments:**

- **`guides/golden-path.md`** and README adoption wayfinding — single install → inline sync → **`Scrypath.search/3`** story (**Phase 29**)
- Oban-shaped consumer proof and example smoke runbook / env / CI mapping (**Phase 30**)
- CONTRIBUTING verify ↔ guarantee matrix + default vs integration CI documentation (**Phase 31**)
- **`STATE.md`** deferred-row triage (**AUDT-01**) (**Phase 32**)
- Doc contracts for **`scripts/smoke.sh`** cwd, **`docs_contract_test.exs`** depth (**Phase 33**)
- README Quick Path ↔ golden path canonical schema + **`phoenix-example-integration`** CI alignment (**Phase 34**)
- README sync authority ↔ **`guides/sync-modes-and-visibility.md`** operator lifecycle parity (**Phase 35**)

**Known deferred items at close:** **`audit-open`** reported **3** rows (Phase 18 UAT listing + two missing quick-task stubs); **acknowledged** at close — see **`STATE.md`** §**Acknowledged at v1.6 milestone close**. Milestone audit status **`tech_debt`** (Nyquist hygiene + optional **`getting-started`** vs golden-path `status` note) — see **`milestones/v1.6-MILESTONE-AUDIT.md`**.

**Archives:** `milestones/v1.6-ROADMAP.md`, `milestones/v1.6-REQUIREMENTS.md`, `milestones/v1.6-MILESTONE-AUDIT.md` · **Git tag:** `v1.6` (planning milestone marker)

---

## v1.5 Operator drift and schema-diff tooling (Shipped + archived: 2026-04-18)

**Phases completed:** 2 phases (27–28), 5 plans

**Hex:** **`scrypath 0.3.3`** (line on Hex at archive; milestone delivered in-repo with planning artifacts)

**Key accomplishments:**

- Read-only **index contract drift** report (`Scrypath.index_contract_drift/2`, `IndexContractDrift.Report`) with bounded dimensions (Phase 27)
- Optional **`include_index_contract_drift`** on reconcile for operator opt-in without new recovery verbs (Phase 27)
- **`mix scrypath.index.contract_drift`** with **`--json`**, parity/drift exit semantics aligned with settings diff (Phase 28)
- Operator docs refresh (**`guides/drift-recovery.md`**, **`docs/operator-support.md`**, **`guides/operator-mix-tasks.md`**) plus auth-free **`mix verify.phase28`** / CI (Phase 28)

**Known deferred items at close:** At milestone archive, three `audit-open` rows were acknowledged (Phase 18 UAT listing noise + two quick_task stubs). **Triaged phase 32 (AUDT-01); see `STATE.md` §Deferred Items.**

**Archives:** `milestones/v1.5-ROADMAP.md`, `milestones/v1.5-REQUIREMENTS.md` · **Git tag:** `v1.5` (planning milestone marker)

---

## v1.3 Search Power That Phoenix Teams Reach For (Shipped: 2026-04-17)

**Phases completed:** 6 phases (18–23), 18 plans

**Key accomplishments:**

- Release-parity mechanization: `mix verify.workspace_clean`, `mix verify.release_parity`, Node pin hygiene, and scheduled published-release drift checks (Phase 18)
- Declarative relevance tuning (synonyms, typo tolerance, ranking rules, distinct, stop words) with managed reindex pipeline, drift read-back, and `mix scrypath.settings.{diff,read}` (Phase 19)
- Faceted search on `Scrypath.search/3` with `%SearchResult.Facets{}`, validated facet filters, and a Phoenix LiveView guide (Phase 20)
- Federated `Scrypath.search_many/2` with native `/multi-search`, partial-failure envelope, telemetry, and multi-index guide (Phase 21)
- Operator polish on `%FailedWork{}` (`reason_class`, attempts, telemetry) plus `guides/drift-recovery.md` (Phase 22)
- v1.2 Nyquist validation closure: evidence under `milestones/v1.2/` and `v1.2-MILESTONE-AUDIT.md` → `compliant` (Phase 23)

**Known deferred items at close:** At v1.3 close, two quick-task stubs were referenced by `audit-open` (since superseded on disk). **Triaged phase 32 (AUDT-01); see `STATE.md` §Deferred Items.**

**Archives:** `milestones/v1.3-ROADMAP.md`, `milestones/v1.3-REQUIREMENTS.md`

---

## v1.4 Public package parity & operator depth (Shipped + archived: 2026-04-17)

**Phases completed:** 3 phases (24–26), 8 plans

**Hex:** **`scrypath 0.3.1`** — https://hex.pm/packages/scrypath/0.3.1 — Release Please PR **#5**, Actions publish run **24589910084** (`release_publish` + `release_parity` green).

**Key accomplishments:** Release Please + post-publish parity on both publish workflows; README / `docs/releasing.md` / contract tests aligned; **`hot_apply/3`** + `mix scrypath.settings.hot_apply` + integration smoke; **`failed_sync_work/2`** rollups + `%Reconcile{}` + **`mix verify.phase26`**.

**Known deferred items at close:** At milestone archive, three `audit-open` rows were acknowledged (two quick_task stubs + Phase 18 UAT noise). **Triaged phase 32 (AUDT-01); see `STATE.md` §Deferred Items.**

**Archives:** `milestones/v1.4-ROADMAP.md`, `milestones/v1.4-REQUIREMENTS.md`, `milestones/v1.4-MILESTONE-AUDIT.md` · **Git tag:** `v1.4` (planning milestone marker; package release tag is **`scrypath-v0.3.1`**).

---

## v1.2 Public Release Trust and Operator Visibility (Shipped: 2026-04-17)

**Phases completed:** 7 phases, 13 plans, 22 tasks

**Key accomplishments:**

- Version-anchored Hex package links and a canonical `mix verify.phase11` gate for Release Please, manifest, and local package alignment
- Clean-consumer compile proof and maintainer recovery runbooks enforced through the Phase 11 release gate
- Scrypath-owned task and result seam contracts for Meilisearch and Oban normalization without runtime rewiring
- Seam-owned Meilisearch and Oban operation references wired through sync while preserving the public Meilisearch-first sync contract
- Seam-owned backfill and reindex workflow references with the Meilisearch-first public boundary locked in docs and telemetry
- Root-level sync status reporting with Scrypath-owned backend and queue visibility across manual, inline, and Oban workflows
- Canonical Phase 13 operator verification evidence plus roadmap and requirement repairs grounded in a fresh `mix verify.phase13 --skip-integration` pass
- Canonical Phase 14 verification evidence, repaired milestone bookkeeping, and plan-index aliases grounded in a fresh `mix verify.phase14` pass
- Shipped the first real public Scrypath release as `0.3.0`, then verified the live GitHub release, Hex package, and HexDocs path

---

| Version | Date | Phases | Plans | Status | Notes |
|---------|------|--------|-------|--------|-------|
| `v1.0` | 2026-04-16 | 7 | 25 | Archived | Ecto-native Meilisearch-first indexing core, search, Oban, reindex, Phoenix docs, and repaired verification history. |
| `v1.1` | 2026-04-16 | 3 | 9 | Archived | Release hardening, docs-safety fixes, and launch-readiness evidence chain archived in `.planning/milestones/v1.1-ROADMAP.md`. |
| `v1.2` | 2026-04-17 | 7 | 13 | Archived | Public release trust, operator visibility, internal operations seam, and the first live public release proof archived in `.planning/milestones/v1.2-ROADMAP.md`. |
| `v1.3` | 2026-04-17 | 6 | 18 | Archived | Search power (relevance, facets, multi-index), operator polish + drift recovery, release-parity gates, v1.2 validation closure — `v1.3-ROADMAP.md` + `v1.3-REQUIREMENTS.md`. |
| `v1.4` | 2026-04-17 | 3 | 8 | Archived | Hex **0.3.1**; `v1.4-{ROADMAP,REQUIREMENTS,MILESTONE-AUDIT}.md`; milestone tag **`v1.4`**. |
| `v1.5` | 2026-04-18 | 2 | 5 | Archived | Index contract drift + Mix + docs + **`mix verify.phase28`**; `v1.5-{ROADMAP,REQUIREMENTS}.md`; milestone tag **`v1.5`**. |
| `v1.6` | 2026-04-19 | 7 | 7 | Archived | Adoption golden path, consumer proof, verify story, **`STATE`** triage, doc contracts **33–35**; `v1.6-{ROADMAP,REQUIREMENTS,MILESTONE-AUDIT}.md`; tag **`v1.6`**. |
| `v1.7` | 2026-04-20 | 3 | 7 | Archived | Facet depth (hierarchical, disjunctive counts, `search_within_facet/4`); `v1.7-{ROADMAP,REQUIREMENTS,MILESTONE-AUDIT}.md`; tag **`v1.7`**. |
| `v1.8` | 2026-04-20 | 3 | 6 | Archived | Multi-index federation (weights, `:all` expansion, docs/contracts); `v1.8-{ROADMAP,REQUIREMENTS}.md`; tag **`v1.8`**. |
| `v1.9` | 2026-04-20 | 2 | 5 | Archived | Per-query relevance & tuning pipeline — phases **42–43**; `v1.9-{ROADMAP,REQUIREMENTS,MILESTONE-AUDIT}.md`; tag **`v1.9`**. |
| `v1.10` | 2026-04-21 | 4 | 14 | Archived | Operator admin UI (OPSUI) — phases **44–47**; Hex **0.3.3** at archive; `v1.10-*` archives. |
| `v1.11` | 2026-04-21 | 3 | 11 | Archived | Operator shell polish — phases **48–50**; `v1.11-*` archives. |
| `v1.12` | 2026-04-22 | 3 | 9 | Archived | Developer onboarding & first-hour QoL — phases **51–53**; `v1.12-*` archives. |
| `v1.13` | 2026-04-22 | 3 | 5 req | Archived | Public polish & narrative coherence — phases **54–56**; Hex **`scrypath 0.3.4`**; `v1.13-*` archives. |
| `v1.14` | 2026-04-22 | 5 | 10 req | Archived | B1 evidence + **LIB-*** QoL + operator playbooks (**57–61**); Hex **`scrypath 0.3.4`**; `v1.14-*` archives. |
| `v1.15` | 2026-04-22 | 3 | 8 req | Archived | OPSUI second slice — phases **62–64**; `v1.15-*` archives. |
| `v1.16` | 2026-04-22 | 3 | 6 req | Archived | Playbook execution & operator honesty — phases **65–67**; `v1.16-*` archives. |
| `v1.17` | 2026-04-23 | 3 | 6 req | Archived | Integration confidence & adopter proof — phases **68–70**; `v1.17-*` archives. |
| `v1.18` | 2026-04-27 | 3 | 10 req | Archived | Sigra integration — phases **71–73**; `v1.18-*` archives. |
| `v1.19` | 2026-04-28 | 3 | 8 req | Archived | Production adoption proof and hardening — phases **74–76**; `v1.19-*` archives. |
| `v1.20` | 2026-05-08 | 3 | 8 req | Archived | Search Module Foundation archive history — phases **77–79**; archive-correction finalized (not branch-tip shipped surface). |
| `v1.21` | 2026-05-23 | 3 | 8 req | Archived | Query Toolkit And Phoenix Edge Helpers — phases **80–82**; `v1.21-*` archives. |
| `v1.22` | 2026-05-24 | 3 | 12 req | Archived | Composition And Real-App Depth — phases **83–85**; `v1.22-*` archives. |
| `v1.23` | 2026-05-24 | 3 | 8 req | Archived | Outside-Adopter Evidence And Support-Truth Reconciliation — phases **86–88**; `v1.23-*` archives. |
