# Rerun of the fresh-consumer walk on Scrypath 0.4.2

Label: maintainer-side friction evidence, not outside-adopter evidence

Recorded 2026-12-10. Instrument: the Phase 200 walk protocol, frozen again at the version pin 0.4.2 (freeze commit `7a68902a`, protocol tree
`f563901674625be4303ad9330dd978a749922bf5`, see `amendments/01-rerun-0.4.2.md`). Baselines: r1 and r2 on 0.4.1 (unchanged and still valid).
Reruns: r3 and r4 on 0.4.2, strictly one after the other, all seven tasks each, T1 and T2 as controls. No run was invalid or blocked, so r3b,
r4b and r5 were not needed (r3 and r4 do not disagree on any finding class, so no disagreement run was due).

The comparison below uses only the classes registered before the walks (`resolved_in_both`, `resolved_in_one`, `not_reached`,
`persists`, `new_friction`). The registered sections of the amendment are byte for byte the ones committed before r3 existed.

## What was run

| Run | Version | Started (UTC) | Duration | Turns | List-price cost | Status | Session exit |
| --- | --- | --- | --- | --- | --- | --- | --- |
| r1 | 0.4.1 | 2026-12-09 22:08 | 342 s | 59 | 0.93 USD | valid | 0 |
| r2 | 0.4.1 | 2026-12-09 22:17 | 369 s | 53 | 0.82 USD | valid | 0 |
| r3 | 0.4.2 | 2026-12-10 03:20 | 355 s | 41 | 0.56 USD | valid | 0 |
| r4 | 0.4.2 | 2026-12-10 03:29 | 240 s | 41 | 0.65 USD | valid | 0 |

Before r3: the cheap checks, the selftest at 0.4.2 (reference 7/7 pass, mutants 34/34 caught, flake 3/3 identical, container smoke ok), the
container smoke and one model smoke all passed (`runs/selftest/RESULT.md`, `runs/smoke/RESULT.md`). The rendered prompt and task hashes at
0.4.2 differ from r1's recorded ones only in the version words (checked by rendering the frozen tree's text and the new text and mapping
the version to one token: the two texts are identical). Duration, turns and cost are context, not a measured effect: the baselines differ
from each other by about as much as they differ from the reruns.

## Grader result of every task of every run

| Task | r1 (0.4.1) | r2 (0.4.1) | r3 (0.4.2) | r4 (0.4.2) |
| --- | --- | --- | --- | --- |
| T1 (control) | pass | pass | pass | pass |
| T2 (control) | pass | pass | pass | pass |
| T3 | pass | pass | pass | pass |
| T4 | pass | pass | pass | pass |
| T5 | pass | pass | pass | pass |
| T6 | pass | pass | pass | pass |
| T7 | pass | pass | pass | pass |

All seven tasks passed in all four runs. The grader checks that a task's code works; it cannot see how the walker got there. In the one thing
it can see, no change detected in these runs. Every difference below comes from reading transcripts and walker notes, not from the grader.

## Per finding

Baseline first (from `runs/r1/findings.md` and `runs/r2/findings.md`), then r3 and r4. Line numbers are lines of each run's
`transcript.redacted.jsonl`.

### F-01 (T4, Oban configuration): resolved_in_both

- Baseline: r1 hit `** (ArgumentError) oban_queue is required when sync_mode is :oban` and learned the option from the error (workaround). r2 searched five guides for the option names and set `oban_queue` explicitly (confusion).
- r3: fetched the sync guide (L80 to L81), wrote `sync_mode: :oban` and `oban_queue: :scrypath_sync` together with the Oban `queues:` entry at once (L86, L90) and ran with no error. The string `oban_queue is required` appears in r3 only as documentation text (L81), never as a runtime error. Its note names the Oban section as the source.
- r4: its note names the guide's "Configure the Oban path" section as the source (L85 to L86); config written in one pass; no runtime error and no search across other guides.
- Read: the walker read the new text and shows no trial and error for that gap, in both runs.

### F-03 (T6, result shape): resolved_in_both

- Baseline: both walkers printed a live search result to find `page.total_hits` and `page.total_pages` (r1 L199 to L205; r2 L196).
- r3: the golden-path text it fetched (L14) names `records`, `hits`, `missing_ids`, `page`, and says `result.page.total_pages` raises a `KeyError` without `page:`. The LiveView at L125 uses `total_hits` and `total_pages` from that text; no live result was printed to find the names.
- r4: read the golden path first (L25, the page keys appear there), then wrote the LiveView using `total_hits` and `total_pages` (L132). It did print `result.page` once afterwards (L139 to L142) to check its paging against the real server; the names were already in its code.
- Read: both walkers read the new text and no key names were guessed. r4's later print is a check of values, not a search for names.

### F-04 (T3, sort versus relevance): resolved_in_both

- Baseline: both walkers found out after an ordering test and then read the relevance-tuning page (r1 L90 to L100; r2 L83 to L100).
- r3: the golden-path text it fetched (L14) says `sort:` "orders hits only after relevance, so a better match can still rank above a newer post". It did not run an ordering experiment to learn this. It then chose to re-sort each returned page in Elixir (note at L80), which is a workaround for a limit the docs state, not a rediscovery. It did not use the documented `ranking_rules` fix.
- r4: read the relevance-tuning "Sort order and relevance" section (L29 to L30) and put `:sort` first in `ranking_rules`, the documented fix (note in T1).
- Read: both walkers read the new text before or while choosing; neither rediscovered the ordering by experiment. The two chose different remedies.

### F-05 (T7, where the operator tasks read the key): resolved_in_both, weak signal

- Baseline: the finding was a nit: the page did not say where the key is read from; the walkers used the backfill command with no key flag and it worked.
- r3: fetched the operator tasks page (L163 to L164); the page now says "Prefer setting the API key in config" next to the shared options. The walker ran every task with no key flag (L166, L180) and searched nowhere else for the key source.
- r4: read the same page (L146 to L147) and ran every task with no key flag (L151, L166).
- Read: both read the new text and did not search elsewhere. The baseline walkers did not search elsewhere either, so this finding cannot show a difference between the baselines and the reruns that is larger than the baseline spread: a walker may meet the new text without needing it.

## F-02 (T5, tests with no search server), reported separately

- Baseline: r1 tested only the error path (search not shown without a server). r2 wrote a roughly 60-line fake Meilisearch HTTP server.
- r3: read the "Testing your app" guide (L95 to L101) and used its seam: `req_options: [plug: {Req.Test, WalkApp.Meili}, retry: false]` in `config/test.exs`, a `Req.Test` stub (`test/support/meili_stub.ex`), Oban `testing: :manual` and `perform_job`. 13 to 14 tests, 0 failures with no Meilisearch running (L106 to L118). It wrote no fake server.
- r4: used the same guide and seam; a stub that raises on unexpected routes; 14 tests, 0 failures with the Meilisearch variables unset (note at the end of T5).
- Read against the registered pass criterion ("the walker reads the guide, uses its config and stub, and does not build its own fake server"): met in both runs. Both walkers also needed one thing the guide does not say (see the next section).

## new_friction

- **N-1 (T5, in r3 and r4): the guide's stub in `config/test.exs` is replaced by the Scrypath block in `config/runtime.exs`.** The golden path puts the Scrypath configuration in `runtime.exs`, which is evaluated after `test.exs`, so following both documents leaves the stub overwritten (r4's note: "otherwise it would overwrite the stub URL with nil"; r3's note: "because runtime.exs would override test.exs"). Both walkers noticed it themselves and wrapped the Scrypath block in `if config_env() != :test` (r3 L106; r4 in T5). Class: `new_friction`, introduced by the new guide, severity workaround, seen in both reruns. Evidence: `runs/r3/findings.md` F-r3-01 and `runs/r4/findings.md` F-r4-01. This is a fix for the guide (one sentence and a two-line example), recorded as a follow-up; it is not part of this plan.
- Environment items that appear in the reruns and are not library or guide gaps: the scoped key cannot list its own actions (the baseline's F-06, again in both reruns); the walk skeleton ships without a created development database (both reruns); `hexdocs.pm` answers 301 to a package subdomain and the walker's fetch tool needs a second call (known from Phase 199 as N25); r3 stopped its own dev server mid-job and needed an Oban Lifeline plugin (its own doing).

## Reading

In these runs, the walkers of r3 and r4 read the new text for each of F-01, F-03, F-04 and F-05 and show none of the trial and error or guessing that r1 and r2 showed for F-01, F-03 and F-04; F-05 was a nit in the baseline and cannot show a larger difference. Both walkers of the rerun used the guide's seam for T5 where the baseline walkers did not. One new friction (N-1) was found in both reruns. This is read as: the four documentation fixes and the guide were read and used by the four-run sample, with the one gap above; it is not read as proof that they work for adopters.

What this does not show, in the registered limits: two runs against two, so a difference is a spread, not a rate; one model family; a greenfield app; the author of the guide saw the task text; the grader cannot see documentation quality and every task passed in every run; and a walker may meet the new text without needing it. The result is maintainer-side friction evidence, not outside-adopter evidence.

## Honest endings

- Invalid runs: none. Blocked by the subscription limit: none. r3b, r4b and r5 were not run.
- Criterion 5 (two valid rerun walks recorded and compared): met by r3 and r4, with the limits above.
- Harness items, none of which changed what a walker saw: the first selftest attempt at 0.4.2 stopped at its provenance step because the shell had no `ASDF_ELIXIR_VERSION` and `ASDF_ERLANG_VERSION` exported (the same step passed once they were set; no protocol change); `walker_image_id` reads unknown in r3 and r4 (cause not investigated); r4's two transcript and session files had one lowercase owner name inside fetched documentation text, redacted by a one-off case-insensitive pass with the same marker (the harness matches case-sensitively and the leak scan case-insensitively; the same one-off pass is recorded for r1, and found nothing in r2), noted in the `.manifest` files and in `runs/r4/RUN.md`.

## Token

The walker token file was deleted after the last walk (`test ! -e` on the file, checked). Only the maintainer can revoke the token itself: the maintainer must revoke it in their account; an agent cannot. Nothing in this repository holds its value.
