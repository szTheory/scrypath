# Phase 203 matched screen evidence

The baseline uses the committed phase checkout before Ops changes. The candidate includes the final retention and fleet-count fixes. The first unverified observation has no historical label. A fleet count with another unverified schema reads “at least 1 Meilisearch task failed”. Both captures used the same disposable standalone Ops test endpoint, frozen UTC clock (2026-04-17T18:00:00Z), Chromium, fonts, reduced motion, 960px viewport height and the existing Control room fixture with one failed backend task for OpsPostA and empty history for OpsPostB. The second fixture adds an unread Oban queue. The routes were /ops/ and /ops/health. No host data was used.

The baseline showed Clear on OpsPostB with an unused queue. The candidate shows Not observed and directs the operator to check Meilisearch access. Both versions preserve the failed task and recovery link. With an unread queue the candidate explains the gap and the absence of an earlier observation. Control room names both affected schemas. Only the verdict, progress evidence and affected scope have approved copy changes.

All 16 pairs matched the expected full visible text. The comparison checked fixed heading and refresh positions, control sizes, identity and action copy, and decoded pixel crops. Of 56 crops, 52 were byte-identical. The four desktop Control room secondary-action crops matched exactly outside the antialiased top corners of the two cards. The corners differed by 8 light or 10 dark pixels per crop with at most 4 levels of channel difference after the cards moved down 64px. Repeated baseline captures also showed minor variation in the sidebar theme controls. The test covers the specified controls and text, with the surrounding page available for visual review. On mobile the longer verdict displaced the recovery action by 23.39px and secondary actions by 150.39px. The original screen captures retain that displacement. A second capture aligned the main container to the baseline coordinates solely for comparison. All eight mobile action crops were byte-identical after alignment. Headings, refresh buttons and identity crops matched in the original images.

Negative controls on disposable copies rejected a missing pair, an unrelated heading pixel change, an unrelated refresh label change, a hidden gap and a false Clear. A second comparison also rejected altered revision, source tree, browser, bundle, interaction state, fixture and file hashes. The mobile dark Control room and light Search health captures show both conditions together with visible navigation. The mounted preview review follows merge.

## Capture identity

Each pair binds both source revisions to the checked source tree, the Chromium executable and version, the CSS and JS bundles, UI font, browser locale, loaded font families, route, viewport, theme, fixed clock, focus and scroll position. The source-tree digest covers library and Ops code, configuration, dependencies, static files and test support. The comparator checks each image, text and geometry digest against its capture record. The full screenshots include the actual layout. The extra mobile alignment images serve only to isolate rasterization from layout movement.

- Baseline revision `cc47e842870aa7f1816ee44188369747026b52f8`, source SHA-256 `b1d378872baa1eb9a99872639ffc5890e05fc2a20619b93e3758ef3b8b0a2ee3`.
- Candidate revision `c4183b00846864dc76e13b365d396d6446984b50`, source SHA-256 `7ea63112a0597d049989a6d486068f8078a4afc9e42f2c7bcbd2943931d28414`.
- Chromium 148.0.7778.96, executable SHA-256 `2447c7bdea8e8ad38b52594f1ba53e18821c05445e8a07ad1cf3b0f23931d89d`.
- Baseline CSS, JS and font SHA-256 respectively `ca90abdff84ea83842dab61854ae53de451624a3d45f9b665a6818dc84ddd184`, `8a0082c7c66f79c980d22414a1297a9ca6aefa5b184aaf98174aaebd71f8b025`, `b9929d2465e7e4731ad39dcf88ab3e92b49f36685a2ec4add82f26ab6aa97a14`.

- The updated CSS SHA-256 is `138d38ffa8a9e0077900a4c9c8f8a827f4f6fa78e812fa16deb07034c0549fb8`. Both versions use the same JS and font. The detail role now measures 14px, 400 weight and 21px line height. Source labels remain 12px.

The digest columns below identify the full PNG and visible text by their SHA-256 prefixes. The raw records and screenshots are local review evidence outside Playwright cleanup.

| Screen | Queue | Theme | Width | Baseline | Candidate |
|---|---|---|---|---|---|
| control | Unused | dark | 1280 | c8726af4a57c / 160072ebec88 | fb921a201ee7 / 70bb780ca101 |
| control | Unused | dark | 390 | c11efa2e5519 / 6a72cf56dc51 | 00ca132e7967 / 4959eac8c23a |
| control | Unused | light | 1280 | d284d8f2950e / 160072ebec88 | 7f141d1d5c43 / 70bb780ca101 |
| control | Unused | light | 390 | 660aff114dd4 / 6a72cf56dc51 | e032a9f9e958 / 4959eac8c23a |
| health | Unused | dark | 1280 | 22a7e66e1414 / 35cbdf54bfdd | 167343fff4e8 / 8eeb076a560d |
| health | Unused | dark | 390 | 0a1f66f901bd / ce940c9df71e | 3101fcc9919e / 38ea829c7fe1 |
| health | Unused | light | 1280 | 8b27c2dd6b30 / 35cbdf54bfdd | 44b51390e5ba / 8eeb076a560d |
| health | Unused | light | 390 | 848171969575 / ce940c9df71e | b8ea9e540a9e / 38ea829c7fe1 |
| control | Unread | dark | 1280 | c8726af4a57c / 160072ebec88 | 569818d154da / a324c7e1cbf9 |
| control | Unread | dark | 390 | c11efa2e5519 / 6a72cf56dc51 | 9f1e9bf3d8c6 / 8a28a0f9c76e |
| control | Unread | light | 1280 | d284d8f2950e / 160072ebec88 | c2b6a88b97ee / a324c7e1cbf9 |
| control | Unread | light | 390 | 660aff114dd4 / 6a72cf56dc51 | eb9cbd7b917c / 8a28a0f9c76e |
| health | Unread | dark | 1280 | f6591f57d981 / adbed18a8603 | df02bda73fe5 / 6db700a865ae |
| health | Unread | dark | 390 | fc7969498627 / 0808fedb6daa | a341a186afcf / d239516b905c |
| health | Unread | light | 1280 | 3fa840ba47d7 / adbed18a8603 | 1951686b4c9e / 6db700a865ae |
| health | Unread | light | 390 | bccc6fc17a6d / 0808fedb6daa | 05456a23b345 / d239516b905c |
