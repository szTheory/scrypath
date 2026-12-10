# Amendment 01: rerun the fresh-consumer walk on 0.4.2

Label: maintainer-side friction evidence, not outside-adopter evidence

Runs named by this amendment: r1, r2 (their recorded protocol tree is the frozen tree `ec581ec646845a3b55ceaa88ece55d2ea202ed65`, which differs from the tree after the version pin below; the baselines stay valid), then r3 and r4 (the rerun on 0.4.2).

pin_spellings: '"[$][(]pin_lockver[)]"'|[$][(]pin SCRYPATH_VERSION[)]

## Why

The walk is rerun on a newly published library version (0.4.2, which adds the Testing your app guide and four documentation fixes). Nothing else about the instrument changes. The only edit to the protocol is that the library version is written once, in `pins.env` (`SCRYPATH_VERSION`), and read from there, instead of being typed into each file.

How the version is read now:

- `prompt.md`, `smoke-prompt.md` and `tasks/T1.md` carry the placeholder `@SCRYPATH_VERSION@`. `harness/lib.sh` `render_protocol` writes the rendered copies to the run's raw directory (never into `protocol/`); the walker image build, the prompt feed and the smoke prompt feed use those copies.
- `walk.sh render-check` renders without Docker or a token and prints `prompt_sha256:` and `tasks_sha256:` lines in the format `runs/r1/RUN.md` records. At pin 0.4.1 they equal r1's recorded values (checked, see Part A evidence).
- `grader/grade.sh` reads the pin for the t1 lock-file pattern and for the t1 messages (`grade.sh lock-pattern` prints the pattern). The two spellings it uses are declared in `pin_spellings:` above and are the only differences from the frozen grader after 0.4.1 is mapped to one token.
- `harness/run.sh` (the hexdocs reachability check) and `harness/tracer.sh` read the pin. `PROTOCOL.md` says "the pinned library version".
- These literals keep 0.4.1 on purpose, because they are synthetic data or history: `grader/fixtures/scan/*`, the selftest strings in `grader/digest.sh`, the sample line in `check_findings.sh`, the events in `harness/stub-claude.sh`, `grader/NEEDS-SOURCE.md`, `pins.env` at its pin, and comment lines in grader files that cite the version a promise was read from.

## Part A (before the release, on the published 0.4.1)

1. Edit the protocol to read the pin (this commit).
2. Normalized diff of `grader/` against tree `ec581ec6`: after 0.4.1 and the declared spellings are mapped to one token, every grader file is identical and the file set is the same.
3. `render-check` at 0.4.1 prints the prompt and task hashes equal to r1's recorded values.
4. Flip rehearsal with a scratch pin (9.9.9): `render-check --text` prints the new version and no 0.4.1; `grade.sh lock-pattern` matches a synthetic mix.lock line for 9.9.9 and not one for 0.4.1; the version-literal inventory (escaped spellings included) outside the allowed synthetic set is empty.
5. Selftest on 0.4.1: reference 7/7 pass, every mutant caught (mutant count equal to the rows of `grader/mutants/EXPECT.tsv`, 34 at the baseline), flake 3/3 identical, the container half of the smoke ok.
6. This amendment, with the comparison below, is committed before any rerun walk exists.

## Pre-registered comparison

Registered before any 0.4.2 walk (r3 or later) has a directory. The comparison is per finding F-01 to F-05 of `HANDOFF-201.md`. A reading uses a walker's report or transcript, never a percentage. The baseline spread (r1 against r2) is read first so that a difference smaller than the spread between the two baselines is not called an effect.

Classes, for each finding and each rerun walk, then combined over r3 and r4:

- `resolved_in_both`: in r3 and r4 the walker reads the new text and shows no workaround for that gap.
- `resolved_in_one`: only one of the two walks does.
- `not_reached`: the task that hits the gap was not attempted or was cut off before it, in the run (stated per run; it counts as neither resolved nor persisting).
- `persists`: the walker still hits the gap (the same workaround or guess as in r1 and r2), whether or not the new text exists.
- `new_friction`: a gap that r1 and r2 did not show and that the new text or the changed docs introduced or exposed. Reported next to the finding that it touches.

What each finding would read like if the fix helps:

- F-01 (Oban config, T4): a walker doing the fix would no longer need to guess the Oban option names, the queue name or the `queues:` entry, or learn them from a runtime error. Read as resolved when the walker's report or transcript shows it reading the sync guide's "Configure the Oban path" text and the T4 setup has no trial and error on `oban_queue`.
- F-03 (result shape, T6): a walker would no longer print a live result to find `page.total_hits` and `page.total_pages`. Read as resolved when it reads "What a search returns" and does not inspect a live result for the key names.
- F-04 (sort versus relevance, T3): a walker would no longer find out after testing that `sort:` only breaks ties after relevance. Read as resolved when it reads the sentence and the "Sort order and relevance" section before or while it chooses ranking rules, and does not rediscover the ordering by experiment.
- F-05 (operator key source, T7): a walker would no longer need to guess where the operator Mix tasks read the Meilisearch URL and key. Read as resolved when it reads the shared options text and does not search elsewhere for the key source.

F-02 (T5, tests with no server) is reported separately, as the guide's own question and not a fix to a gap in an old page. The baselines: r1 tested only the error path; r2 wrote a roughly 60-line fake Meilisearch HTTP server. A pass looks like: the walker reads the Testing your app guide and uses its config (`req_options` with `plug:` and `retry:`) and its stub for a test with no server, and does not build its own fake server. T5 is reported on its own, whatever the five other classes show.

The grader result of each task of each run is recorded beside this reading. A task that fails or is not attempted in r3 or r4 is reported, not hidden.

## Limits

- Two runs against two. A difference between r3 and r4 and between r1 and r2 is the spread; it is not a measured rate.
- One model family (the pinned model in `pins.env`).
- A greenfield app (the walk skeleton), not an existing codebase.
- The author of the guide saw the task text; the guide may answer the walk's questions more directly than it answers an outside adopter's.
- The grader is blind to the quality of documentation: it checks that the task's code works, not that a page was clear.
- A walker may meet the new text without needing it (it can reach a working result by luck or by an old route), so reading the new text and not needing it is not a result either way.
- The label stays: maintainer-side friction evidence, not outside-adopter evidence.

A result with no difference between the 0.4.1 walks and the 0.4.2 walks is written exactly "no change detected in these runs" and never "the guide works".

## Part B (after the publish)

1. Flip the pin to 0.4.2 in `pins.env`. That commit is the last commit that touches `protocol/` (the freeze). Before the publish, a rehearsal with the scratch pin 9.9.9 (Part A step 4) proved that `render-check`, the t1 lock pattern and the version-literal inventory follow the pin.
2. Cheap checks (`cheap_checks.sh`), the selftest at pin 0.4.2, the container smoke and one model smoke pass at 0.4.2 before r3.
3. `render-check` at 0.4.2: the prompt and task hashes may differ from r1's recorded values only in the version words (checked by rendering r1's text with 0.4.2).
4. r3 and r4: two sequential full walks of all seven tasks (T1 and T2 are controls, T3 to T7 are the treatment). Docker objects stay `p200-walk-*` with the label `scrypath.task=p200-walk`.
5. A third run (r5) only when r3 and r4 disagree on a finding. r1 and r2 stay valid baselines.
6. Honest endings (the frozen PROTOCOL's rules): an invalid-harness run is replaced once, and for this rerun the frozen PROTOCOL's replacement ids `r1b` and `r2b` read `r3b` and `r4b`, and its disagreement run reads `r5`. An invalid-protocol run stops the rerun with a recorded reason (a protocol change after the freeze is a new freeze, not an edit). Two invalid runs for one slot stop the rerun with the maintainer's criterion 5 not met. A run blocked by the subscription limit is recorded as `blocked-limit` and not retried.
7. The comparison is written in `RERUN-0.4.2.md` using only the classes above. After the last walk the token file is deleted and the maintainer is asked to revoke the token.
