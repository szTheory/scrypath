# Phase 202 delivery

The implementation is verified. The delivery gate requires hosted checks on the exact PR head before merge.

## Local evidence

| Check | Result |
| --- | --- |
| Focused diagnosis and reader regressions | 118 passed with warnings as errors. Strict Credo and formatting passed. |
| Keyed visibility | Passed with disposable Meilisearch v1.15. Target scope matched the master control for known history. Empty, hidden and denied reads did not clear. |
| Backend | Passed in 34 s with keyed Meilisearch and disposable Postgres. |
| Package | Passed in 337 s. |
| Ops UI | Passed in 504 s with disposable Postgres. No Ops screen source changed in this phase. |
| Core | Passed in 895 s using the normal build layout. |
| Repository contracts | Passed in 627 s with Git access. |
| Pre-push | Passed in 104 s, including workflow, namespace and focused Node checks. |

The first core attempt inherited a custom build path in nested consumers. A separate compile probe expected the standard test build. Recompiling the missing Ecto modules and restoring the normal build layout resolved those failures. A standalone contrast rerun timed out under concurrent load. The full core and repository suites subsequently passed that check. The package consumer timeout also cleared on the normal core run.

The mounted proof initially built all three stages but the disposable Buildx driver retained results in its cache. The verifier requires locally loaded images. The retry enables default image loading and reuses the verified local layers. Hosted CI remains the cold-build gate.

## Review decisions

A contradictory task page or a repeated terminal ID could hide work. Missing summaries and an incompatible queue state could also yield a false clear. Regression tests reproduced these cases before the fixes. Only an unfinished task may advance to a terminal state. Review and security checks closed the findings. The byte guard is verified directly with encoded multibyte fixtures at and above the limit.

## Hosted findings

PR 244 initially exposed an unreachable fallback in the diagnosis reader. The existing readers return only success or error tuples. Removing that branch cleared Dialyzer locally, and the focused regressions passed again. The dependency audit also flagged existing Decimal, Mint, Plug and Cloak versions. The diagnosis work changes no dependency or lockfile. Track dependency upgrades independently.

The initial hosted backend and package jobs took 74 and 109 seconds. The local core and repository contracts spent most of their time in synchronous checks. The contrast test repeatedly boots a copied repository for each mutation. Profile that repeated setup before changing its coverage.
