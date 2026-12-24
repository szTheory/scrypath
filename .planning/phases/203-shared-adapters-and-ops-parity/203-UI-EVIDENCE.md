# Phase 203 matched screen evidence

The baseline uses the committed phase checkout before Ops changes. The candidate uses the shared collector with the Control room success-history fix. Both captures used the same disposable standalone Ops test endpoint, frozen UTC clock (2026-04-17T18:00:00Z), Chromium, fonts, reduced motion, 960px viewport height and the existing Control room fixture with one failed backend task for OpsPostA and empty history for OpsPostB. The second fixture adds an unread Oban queue. The routes were /ops/ and /ops/health. No host data was used.

The baseline showed Clear on OpsPostB with an unused queue. The candidate shows Not observed and directs the operator to check Meilisearch access. Both versions preserve the failed task and recovery link. With an unread queue the candidate explains the gap and the absence of an earlier observation. Control room names both affected schemas. Only the verdict, progress evidence and affected scope have approved copy changes.

All 16 pairs matched the expected full visible text. The comparison checked fixed heading and refresh positions, control sizes, identity and action copy, and decoded pixel crops. Of 56 crops, 52 were byte-identical. The four desktop Control room secondary-action crops matched exactly outside the antialiased top corners of the two cards. The corners differed by 8 light or 10 dark pixels per crop with at most 4 levels of channel difference after the cards moved down 64px. Repeated baseline captures also showed minor variation in the sidebar theme controls. The test covers the specified controls and text, with the surrounding page available for visual review.

Negative controls on disposable copies rejected a missing pair, an unrelated heading pixel change, an unrelated refresh label change, a hidden gap and a false Clear. The mobile dark Control room and light Search health captures show both conditions together with visible navigation. The mounted preview review follows merge.

## Capture identity

The two digest columns identify each pair's full PNG and visible text, in that order. Captures and comparison scripts are local review evidence outside Playwright cleanup.

| Screen | Mode | Theme | Width | Baseline | Candidate |
|---|---|---|---|---|---|---|
| control | Unused | dark | 1280 | c8726af4a57c / 160072ebec88 | 69b9c019ddaa / 850033f65b54 |
| control | Unused | dark | 390 | c11efa2e5519 / 6a72cf56dc51 | 45074600b2c4 / fba087945765 |
| control | Unused | light | 1280 | d284d8f2950e / 160072ebec88 | 6464f5b4e9a2 / 850033f65b54 |
| control | Unused | light | 390 | 660aff114dd4 / 6a72cf56dc51 | fcfbecc03436 / fba087945765 |
| health | Unused | dark | 1280 | 22a7e66e1414 / 35cbdf54bfdd | 56fe4cfbbaf9 / 737fab37e620 |
| health | Unused | dark | 390 | 0a1f66f901bd / ce940c9df71e | a6730a844bda / 7d7a77249b6a |
| health | Unused | light | 1280 | 8b27c2dd6b30 / 35cbdf54bfdd | a88a0ee1f51c / 737fab37e620 |
| health | Unused | light | 390 | 848171969575 / ce940c9df71e | 788f371e5be6 / 7d7a77249b6a |
| control | Unread | dark | 1280 | c165fc4013bb / 160072ebec88 | 50d828e0d686 / bb90690ca1ac |
| control | Unread | dark | 390 | c11efa2e5519 / 6a72cf56dc51 | 52371a0d1f5a / 2ab8c0c09906 |
| control | Unread | light | 1280 | d284d8f2950e / 160072ebec88 | dae39fd654c5 / bb90690ca1ac |
| control | Unread | light | 390 | 660aff114dd4 / 6a72cf56dc51 | 72cedb25591c / 2ab8c0c09906 |
| health | Unread | dark | 1280 | f6591f57d981 / adbed18a8603 | 201df43b97ae / 5d183bcf999f |
| health | Unread | dark | 390 | fc7969498627 / 0808fedb6daa | 2c7a7565ca78 / cfa9ce7c0cdb |
| health | Unread | light | 1280 | 3fa840ba47d7 / adbed18a8603 | 91463bdcefe7 / 5d183bcf999f |
| health | Unread | light | 390 | bccc6fc17a6d / 0808fedb6daa | d3eec403d70b / cfa9ce7c0cdb |
