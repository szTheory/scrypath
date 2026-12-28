# Phase 204 discussion

The maintainer approved the public interfaces, format and quiet Mix invocation in the preceding phases. The three discussion reviews covered incidents and privacy, deployment and permissions, and executable guidance. The selected approaches are in [context](204-CONTEXT.md).

## Alternatives considered

- A live-only incident matrix would make failures hard to reproduce. Use deterministic test cases and a separate real permission proof.
- Starting a worker for fresh evaluation would change the observation. Exercise both a fresh VM and an already-running node. Test the minimum grants with positive and negative controls.
- An isolated guide test missed the runtime override. Use the actual combined examples with a failing control and a fresh process.
- A pending rebuild is not proof of pending work on the live index. Keep the existing read boundary and make its limits clear to the operator.

No new authority or public contract change is needed.
