# Progress

## Shipped before the astronomy expansion

- `d9fd567` — optional local identity and daily discovery feed.
- `f8ef175` — approved identity 1.0 decisions and four discovery sections.
- Earlier commits — five-tab RTL shell, prayer times, Quran, audio, hadith, search, Ask worker, first astronomy screens, event catalog and sources documentation.

## Astronomy calculation-first expansion

Append here after each reviewed milestone. Format: **done / risky / next**.

### Engine (done, committed as `8b64761`)

- done: pinned `astronomia 1.1.1` facade in `lib/features/astronomy/engine/`; local Espenak–Meeus ΔT, Coptic calendar, IAU constellation lookup and documented JDE overloads; bundled IAU assets with BSD-3-Clause notice and `pubspec.yaml` declarations.
- done: one-time JPL Horizons snapshots in `test/fixtures/` with URL, parameters and fetch timestamps; 26 golden/fixture tests in `test/astronomy/engine_*_test.dart` covering Meeus examples 7.a, 12.a, 15.a, 22.a, 25.a, 47.a, 48.a, 49.a/b, Horizons ecliptic-of-date positions, Coptic round-trips and 88 IAU constellations.
- done: `docs/ASTRONOMY.md` now records equations, references, per-type tolerances, frame caveats and limits; failing a tolerance fails the test rather than weakening it.
- verified: `dart format lib test`, `flutter analyze` (No issues found!), `flutter test test/astronomy/engine_*_test.dart` (26/26 passed) on Flutter 3.50.1 / Dart 3.14.0.
- risky: Horizons RA/Dec uses ICRF while the engine returns true equinox of date; tests therefore compare only ecliptic-of-date columns with a justified ±0.002° tolerance.

### Egyptian heritage (done, committed separately after gates)

- done: `assets/astronomy/egyptian_heritage.json` with 7 HTTPS sources fetched 2026-11-28 and 8 entries covering Sirius/Sopdet `arcus visionis`, Nile relation, Sothic cycle, decans, temple ceilings, pyramid orientation, researcher hypotheses and one explicitly corrected unverified claim.
- done: `EgyptianHeritageCatalog.fromJson/load` validates the exact three Arabic labels, HTTPS sources, source references, the unverified prefix and forbidden personal/astrological phrases; invalid catalogs throw instead of silently falling back.
- done: Settings-only `EgyptianHeritageScreen` reads the bundled catalog, shows source links, and computes the Coptic conversion and Sothic position from `engine/coptic.dart`; no sixth tab and no `shell.dart` change.
- done: `test/astronomy/egyptian_heritage_catalog_test.dart` (5 tests) plus hub/screen widget assertions; targeted run passed 14/14.
- risky: the app deliberately does not predict a yearly Sirius heliacal rising date; historical proper motion and ancient ΔT uncertainty are outside the committed engine scope, so only documented `arcus visionis` criteria are displayed.
- verified: `dart format .`, `flutter analyze` (No issues found!), full `flutter test` (128/128 passed), `flutter build apk --debug` succeeded on Flutter 3.50.1 / Dart 3.14.0.

### Astronomy tool-use Worker (done, committed separately; not deployed)

- done: `astronomy-engine@2.1.19` (MIT) pinned in `server/cloudflare-worker/package.json`; 15 validated tools with JSON schemas, 12 curated reference notes in `docs/astro_reference/`, a bounded Anthropic tool-use loop (8 calls, 25 s) and a response table of raw calculation results plus Arabic explanation.
- done: Worker tests cover whitelist rejection, the 8-call cap, out-of-range dates and library-produced values; `npm test`, `npm run typecheck` and `wrangler deploy --dry-run` passed.
- risky: the Worker is not deployed and no Anthropic key is stored in the repository; Cloudflare rate limiting and the final model ID still need release-time verification.
- next: Flutter client renders the table, filters unmatched model numbers, adds the fixed disclaimer, and credits Astronomy Engine in the «المصادر» screen.

### Remaining milestones (not started)

- [ ] Year events: monthly browser, type filter, local "ذكّرني"
- [ ] Birth-sky geometric aspects with documented orbs and tool-based explanations
- [ ] Flutter Ask Astronomy client with number sanitization and sources attribution
- [ ] Cross-check fixtures from astronomy-engine (1900–2100) and Dart tolerance tests
- [ ] Final gates: format, analyze, test, debug APK, docs, `git status`
