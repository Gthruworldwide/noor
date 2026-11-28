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

### Flutter astronomy client (done, committed as `47d1e40`)

- done: `AstronomyAiResult.fromJson` accepts only the 15 whitelisted tools, unique `callId`s, at most 8 rows and HTTPS reference URLs; parse failures are surfaced instead of silently dropping data.
- done: `sanitizeAstronomyExplanation` allows only numeric leaves and ISO dates parsed from `raw`; model-supplied `params`, reference prose and arXiv/URL digits can no longer authorise a number in Arabic explanation text. Unmatched sentences are removed and the app shows «تم حذف أرقام أو تواريخ لم تأتِ من جدول الحساب.»
- done: `AstronomyAskScreen` renders `params`/`raw`/reference per call, then the fixed `AppConstants.astronomyDisclaimer = 'معلومات فلكية تعليمية، وليست تنبؤًا'` under every result. The disclaimer is never read from the Worker response.
- done: Settings-only hub entry and tests for strict parsing, `mode:"astronomy"` requests, sanitized numbers, warning text and app-rendered disclaimer.
- verified: `flutter analyze` (No issues found!), full `flutter test` passed on Flutter 3.50.1 / Dart 3.14.0.

### Birth-sky aspects (done, committed as `6ba9569`)

- done: local root search on signed ecliptic longitude for conjunction 0°, quadrature ±90° and opposition 180°, with greatest elongation as a searched maximum of Sun–Mercury/Venus elongation; documented orbs are 5°/3°/5°/1° and are asserted as constants in tests.
- done: bisection refines each crossing; `measuredDeg` is recomputed from local geometry at the returned instant, not copied from the target or from narrative text.
- done: aspect cards show Arabic body/kind names and orb only. The explanation button sends a generic physical-meaning question to `AstronomyAskScreen`; birth date, time and coordinates are never sent to the Worker.
- risky: quadrature is a geocentric longitude configuration, not an observer-relative horizon event; the UI states this and gives no personal interpretation.
- verified: dedicated geometry tests plus repository/UI assertions; full `flutter test` passed.

### Sources screen (done, committed as `e82555e`)

- done: Settings-only `AstronomySourcesScreen` reads bundled `NOTICE.md` (IAU/d3-celestial BSD-3-Clause) and a verbatim `ASTRONOMY_ENGINE_LICENSE.md` (astronomy-engine 2.1.19, MIT, Don Cross); every listed external URL is HTTPS and no secret is present.
- done: hub card and widget/data tests verify the licenses, links and absence of `ANTHROPIC_API_KEY`.
- verified: `flutter analyze` and full `flutter test` (142/142) passed.

### Cross-check fixtures (done, committed as `830a79b`)

- done: dev-only `server/cloudflare-worker/scripts/generate-fixtures.ts` (`npm run generate:fixtures`) produced `test/fixtures/astronomy_engine_1900_2100.json` on 2026-11-28 from pinned `astronomy-engine@2.1.19`; the snapshot records library, MIT license, generator, generation time and tolerances.
- done: `test/astronomy/engine_crosscheck_test.dart` compares 588 ecliptic-of-date positions (seven bodies, 1900–2100) within 1′, 40 Moon-phase/season instants and 10 Cairo rise/transit/set rows within 120 s. Tests read the checked-in file and never call npm or the network.
- done: the cross-check exposed two real defects, both fixed rather than hidden: Worker `body_position` rotated to the ecliptic of date before calling `Ecliptic()` (double rotation), and `moonPhaseEventsInYear` missed phases in the first/last days of a year. A Worker regression test and a twice-monthly candidate grid now cover them.
- verified: `npm test` 5/5, `npm run typecheck`, targeted Flutter engine tests, `dart format lib test`, `flutter analyze` (No issues found!) and full `flutter test` 146/146.
- risky: the sample is every 10 years in four months plus five representative years for events, not a daily ephemeris; the Worker is still not deployed.

### Year events (done, committed with the year-events changes)

- done: `YearEventBuilder` converts engine output into sourced `SkyEvent`s: Moon phases (Meeus ch. 25), seasons (ch. 27), naked-eye planetary phenomena (ch. 36) and Sun/Moon rise/set (ch. 15); eclipses and meteor showers come only from the fixed NASA/IMO snapshot. No event is authored by the model or by prose.
- done: `AstronomyRepository.eventsForMonth` caches one month at a time under `astro_year_v1:<year>-<month>:<lat>:<lon>`, rejects years outside 1900–2100, re-computes corrupt snapshots and never displays an event without a verified source.
- done: Settings-only `AstronomyYearScreen` with month navigation, six category filters, explicit observing-location label, source/time-precision-aware cards and a local «ذكّرني» button. Bulk sync uses ids 2000–2059; ad-hoc reminder ids are 2060–2099; `cancelAll` is never called and other feature ids are untouched.
- done: tests cover month coverage, unique/sorted sourced events, catalog-only eclipses/showers, coordinate-sensitive caching, rejected years, reminder id ranges, absence of `cancelAll(`, month navigation, filtering and reminder scheduling.
- risky: NASA/IMO data is a fixed snapshot, so newly announced events can be absent; Meeus ch. 36 phenomena are mean events, not definitive observation times; ad-hoc notification delivery itself has not been verified on a physical device.
- verified: `dart format .`, `flutter analyze` (No issues found!), full `flutter test` (154/154), `flutter build apk --debug`, Worker `npm test` (5/5), `npm run typecheck` and `wrangler deploy --dry-run`; targeted year/notification/UI tests also passed during implementation.

### Dependency verification (done, committed as `34cb363`)

- done: `astronomia` latest release confirmed as `1.1.1` (published 2026-08-04, SDK `^3.11.1`) from the pub.dev API; `LICENSE` fetched from the actual upstream repository is MIT, `Copyright (c) 2026 Daniel Vilela`.
- done: cloned at tag `1.1.1`; `dart analyze lib` reported `No issues found!` and `dart test` passed **222/222**. The only full-analysis notes are in the upstream package's own tests, with zero issues in `lib/`.
- done: `docs/ASTRONOMY.md` records the version, license URL, analysis and test results; the license is unambiguous, so no clarification stop was needed. This app pins `astronomia: 1.1.1` exactly and imports only public `lib/<module>.dart` files, never `src/`.

### Publishable `noor_sky` package (done, committed as `0bd886f`)

- done: `packages/noor_sky/` is a pure-Dart MIT package with Gregorian↔Coptic↔ancient Egyptian civil conversion, documented Sirius heliacal criteria (`arcus visionis`, proper motion, precession, explicit uncertainty), IAU boundary lookup, geometric aspects with documented orbs, a full API catalogue in `README.md`, `CHANGELOG.md`, `THIRD_PARTY_NOTICES.md`, an example and docstrings carrying reference/equation/example.
- done: the app now delegates Coptic/ancient-Egyptian dates, IAU lookup, heliacal criteria and aspect geometry to this package instead of duplicating them.
- verified: `dart analyze` `No issues found!`; `dart test -r compact` **14/14**; `dart pub publish --dry-run` produced a 45 KB archive with **one warning**: add a public `homepage` or `repository` field.
- risky: the configured remote `https://github.com/Gthruworldwide/noor.git` currently returns 404, so no public URL was invented. Publication should wait until a reachable public repository URL exists.

### Single app facade (done, committed as `d3c466a`)

- done: `lib/features/astronomy/engine/sky_engine.dart` is the only app-facing entry point for body position, angular separation, elongation, conjunction/quadrature/opposition search, Moon phase and phase times, equinoxes/solstices, rise/set/transit and IAU constellation; `engine.dart` remains a compatibility barrel.
- done: `sky_calculator.dart`, `astro_time.dart`, `astronomy_repository.dart`, `year_event_builder.dart` and `egyptian_heritage_screen.dart` now consume `SkyEngine` only; `SkyBodyId` gained Uranus/Neptune for the nine-body sky while `kClassicalBodies` keeps naked-eye aspect searches to the five ancient planets.
- done: `test/astronomy/sky_engine_facade_test.dart` asserts facade coverage and that presentation/domain code never imports `package:astronomia/...` directly.
- verified: targeted facade/engine tests and `flutter analyze` passed.

### Expanded cross-check fixture (done, committed as `d814b60`)

- done: `generate-fixtures.ts` now emits 756 positions (9 bodies × 21 years × 4 months), 60 separations, 40 phase/season events and 80 Sun/Moon rise/transit/set rows at Cairo, Alexandria, London and Sydney; the fixture records library, version `2.1.19`, MIT license, generation time and tolerances.
- done: the generator filters `SearchHourAngle` to the requested UTC date so transit uses the same day window as rise/set and as the Dart facade. Test tolerances remain **1 arcminute** for positions/separations and **120 s** for events.
- verified: targeted cross-check tests passed; the checked-in fixture is read from disk only, with no npm or network access during Flutter tests.

### UTC-day rise/set fix (done, committed as `124ae8c`)

- done: a wider fixture exposed two real engine defects — a post-midnight moonset was wrapped onto the same UTC date, and a single hour-angle correction left a ~63-minute moonrise error. Neither was hidden by changing the fixture or the tolerance.
- done: public rise/set APIs now bracket and bisect true-altitude and hour-angle crossings on the absolute UTC timeline, matching the Worker's one-day `SearchRiseSet`/`SearchHourAngle` window; a transit just after midnight is excluded and a moonset just after midnight stays on the day it is seen. The Meeus example 15.a helper is retained for the published golden test.
- done: `test/astronomy/engine_bodies_test.dart` gained a regression test for the post-midnight moonset.
- verified: `engine_crosscheck_test.dart`, `engine_bodies_test.dart` and `sky_engine_facade_test.dart` passed together; no tolerance was weakened.

### Remaining milestones

- [x] Final gates: `dart format .` (136 files, 0 changed), `flutter analyze` (No issues found!), full `flutter test` (**161/161**), `flutter build apk --debug`, Worker `npm test` (**5/5**), `npm run typecheck` and `npx wrangler deploy --dry-run` all passed; no push or deploy was performed.
- [x] `noor_sky` package gates: `dart analyze` (No issues found!), `dart test` (**14/14**), `dart pub publish --dry-run` (one warning: public `homepage`/`repository` missing).
- [ ] Publish `noor_sky` to pub.dev once a reachable public repository URL is available for the `homepage`/`repository` field.
- [ ] iOS build/device verification remains untested: no Xcode or iOS device in this environment. Cloudflare rate limiting, the final model ID and notification delivery on a physical device still need release-time verification.
