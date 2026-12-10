# Docker resource record (0.4.2 rerun)

label: maintainer-side friction evidence, not outside-adopter evidence
date: 2026-12-10

Task-scoped names: containers, networks and volumes `p200-walk-<run>-*` (runs s1, s2, r0 selftest, r3, r4 and any r3b, r4b, r5), label `scrypath.task=p200-walk`;
the release smoke used `p201-*` and is recorded in 201-RELEASE.md. Other projects' containers and volumes were running throughout and were never touched.

before (docker system df, taken before the first rerun walk object was created):
    TYPE            TOTAL     ACTIVE    SIZE      RECLAIMABLE
    Images          246       47        105.5GB   60.72GB (57%)
    Containers      57        14        7.097GB   7.089GB (99%)
    Local Volumes   138       55        42.61GB   14.61GB (34%)
    Build Cache     296       0         32.46GB   21.32GB

after (docker system df, after the last walk and `walk.sh cleanup`):
    TYPE            TOTAL     ACTIVE    SIZE      RECLAIMABLE
    Images          246       47        105.5GB   60.72GB (57%)
    Containers      57        14        7.097GB   7.089GB (99%)
    Local Volumes   138       55        42.61GB   14.61GB (34%)
    Build Cache     296       0         32.46GB   21.32GB

filters after the last walk: `docker ps -a`, `docker network ls` and `docker volume ls` filtered by the name `p200-walk` print nothing; `docker ps -a` filtered by the label `scrypath.task=p200-walk` prints nothing; no image carries the label. The task-scoped buildx configuration directory was removed. Totals equal the before reading; nothing of another project was touched or pruned.
pulled_images_removed: postgres:16-alpine (pinned by digest in pins.env), removed by `walk.sh cleanup` as in the Phase 200 record.
