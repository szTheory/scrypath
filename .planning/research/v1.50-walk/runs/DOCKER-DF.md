# Docker resource record (Phase 200 walk)

label: maintainer-side friction evidence, not outside-adopter evidence
date: 2026-12-09

Task-scoped names: containers, networks and volumes `p200-walk-<run>-*` (runs s1, r0 selftest, r1, r2), label `scrypath.task=p200-walk`,
buildx builder `p200-walk-builder`. Many other projects' containers and volumes were running throughout and were never touched.

before:
    TYPE            TOTAL     ACTIVE    SIZE      RECLAIMABLE
    Images          247       47        106GB     59.39GB (56%)
    Containers      57        14        7.097GB   7.089GB (99%)
    Local Volumes   138       55        42.57GB   14.61GB (34%)
    Build Cache     296       0         32.46GB   21.32GB

after:
    TYPE            TOTAL     ACTIVE    SIZE      RECLAIMABLE
    Images          246       47        105.5GB   60.72GB (57%)
    Containers      57        14        7.097GB   7.089GB (99%)
    Local Volumes   138       55        42.58GB   14.61GB (34%)
    Build Cache     296       0         32.46GB   21.32GB

volumes_before: 390 volumes (sorted-list sha256 prefix 09464d1d54c18229)
volumes_after: 390 volumes (sorted-list sha256 prefix 09464d1d54c18229); difference: none
images_before: 205 image ids from `docker images -q` (sha256 prefix d0ff9df55da39a6d)
images_after: 205 image ids from `docker images -q` (sha256 prefix d0ff9df55da39a6d); difference: none
containers_and_networks: the before and after id lists are identical (57 containers, 53 networks)
pulled_images_removed: postgres:16-alpine (pinned by digest in pins.env; absent before the task, pulled by it, removed by cleanup)
pulled_images_kept: the pinned Elixir and Meilisearch images were already present before the task and were kept; the Alpine and Node base images are not in the Docker daemon before or after (the buildx builder pulled them into its own cache, which was removed)
task_images_removed: p200-walk-image:walk, p200-walk-proxy:walk and three dangling build leftovers carrying the label scrypath.task=p200-walk
build_cache: the task-scoped builder `p200-walk-builder` and its local cache directory were removed; the default builder's cache is unchanged (296 entries, 32.46GB before and after)
note: `docker system df` shows 247 image records before and 246 after although the visible image ids are identical; the one-record difference was not traced (most likely an unreferenced layer record released when the task images were removed). No image of another project was removed by name or id.
note: the volume and image lists are recorded as counts and hashes, not names, because they hold other projects' resource names.
