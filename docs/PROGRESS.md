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

- done: `astronomy-engine@2.1.19` (MIT) pinned in `server/cloudflare-worker/package.json`; 15 base validated tools with JSON schemas (plus 10 verified generated `maadelat` formula tools, 25 total), 12 curated reference notes in `docs/astro_reference/`, a bounded Gemini `generateContent` function-calling loop (8 calls, 25 s) and a response table of raw calculation results plus Arabic explanation.
- done: Worker tests cover whitelist rejection, the 8-call cap, out-of-range dates, library-produced values, the Gemini key header/model endpoint, `refs` JSON mode and `functionDeclarations`/`functionResponse` round trips; `npm test` (15/15), `npm run typecheck` and `wrangler deploy --dry-run` passed.
- risky: no Gemini key is stored in the repository; Cloudflare deployment, the Worker Secret and edge rate limiting still need release-time verification.

### Flutter astronomy client (done, committed as `47d1e40`)

- done: `AstronomyAiResult.fromJson` accepts only whitelisted tools (15 initially, 25 now with the 10 verified generated formula tools), unique `callId`s, at most 8 rows and HTTPS reference URLs; parse failures are surfaced instead of silently dropping data.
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
- done: hub card and widget/data tests verify the licenses, links and absence of `GEMINI_API_KEY`.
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

### Publishable `noor_sky` package (superseded; removed in the `maadelat` milestone below)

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

### Unified `maadelat` package and generated formula tools (done, not published/deployed)

- done: the superseded `packages/noor_sky/` was removed and replaced by the single publishable pure-Dart `packages/maadelat@0.1.0`. Its public `astronomy`, `egypt` and `islamic` modules expose 11 registered formulas with stable ids, Arabic/English names, units, ranges, references, expected accuracy, `verified`/`experimental` status and deterministic evaluators; `FORMULAS.md` is generated, not hand-written.
- done: `SkyEngine` remains the only app facade. It now delegates to `maadelat` for aspect search, IAU boundaries, Sirius criteria and Sothic drift; Coptic conversion is delegated to app-only `kiahk 0.1.6` with the Julian-style `year % 4 == 3` leap rule. The facade uses the documented 1461 civil-year Sothic mean (1460 Julian years), explicitly distinguished from the historical 1460 label.
- done: the Worker derives 11 formula tools from `packages/maadelat/formulas.json` plus 15 base tools (26 total), executes each formula deterministically, and returns its formula row/reference through `lookup_reference`. Sirius `Horizon` receives RA in sidereal hours. The app whitelist has a test that derives tool names from the same generated file, so a new formula cannot be silently rejected.
- verified: `maadelat` `dart format .` (0 changed), `dart analyze` (No issues found!), `dart test -r compact` (**24/24**), example run, `dart run maadelat:export --check`, `dart doc` (0 warnings/errors) and `dart pub publish --dry-run` (94 KB archive, one expected `homepage`/`repository` warning). Worker `npm test` (**9/9**), `npm run typecheck` and `npx wrangler deploy --dry-run` passed. App `dart format .`, `flutter analyze` (No issues found!) and full `flutter test` (**163/163**) passed.
- risky: no real pub.dev publish, push, Worker deploy, Android/iOS build or physical-device run was performed in this milestone. The configured remote is still 404, so no public repository URL was invented.

### Pure-Dart numerics and dev-time proposal gate (done, not published/deployed)

- done: added dependency-free `packages/maadelat/lib/numerics.dart` and `lib/src/numerics/`: sourced constants in one file, bisection/Newton/Brent roots, RK4 and adaptive Dormand–Prince, leapfrog/Yoshida n-body integration with energy-drift measurement, Lagrange/Chebyshev/spline interpolation, polynomial/Fourier least squares, and deterministic interval/Monte-Carlo uncertainty. `numerics` is exported before `astronomy`/`egypt`.
- done: Kepler's equation and aspect-event searches now use those root solvers instead of private ad-hoc loops. Every `Formula` now carries `errorBound`, `errorBoundUnit`, `measuredError`, `validityRange`, `method` (`analytic`/`numeric`/`approximate`), `kind` (`math`/`empirical`) and `derivation`; verified rows must also pass an independent reference test.
- done: dev-only proposals live in `dev/proposals/`. `dart run maadelat:review_proposals` tests the full validity range with disjoint `fit`/`holdout` points against a high-accuracy reference, records measured error and derivation, and promotes only when the maximum error is below the declared bound. `astronomy.kepler_series_approx` was narrowed to `e = 0..0.3`, declared `0.005 rad`, and verified with fit `0.003030596812336528 rad` and holdout `0.0034810223362919945 rad` over 1520 cases. Failures stay experimental and never reach Worker/app tools.
- done: the generated catalogue has **13 rows: 10 verified, 3 experimental**. Only the 10 approved rows become Worker tools/lookups, so the tool total is 25 (15 base + 10 formula). Experimental empirical rows (`astronomy.greatest_elongation` ±5 deg, `egypt.sirius_heliacal_estimate` ±2 day, `egypt.sothic_drift` ±1 day) always show their margin in `FORMULAS.md`; the app parses/displays `errorMargin` when a reference supplies it.
- done: mandatory tests added for Kepler `e = 0..0.99` vs a 20-decimal reference, long-run Earth/Sun/Moon energy and angular-momentum conservation, boundaries of every tool, metadata guards that fail a verified formula without `error_bound` or a reference test, and approval/report drift.
- verified: package `dart format .` (0 changed), `dart analyze` (No issues found!), `dart test -r compact` (**75/75**), export and review `--check` modes, example run and `dart doc` (0 warnings/errors). Full `/verify` passed (`flutter pub get`, `dart format .`, `flutter analyze` No issues found!, `flutter test` **164/164**). Worker `npm test` (**11/11**) and `npm run typecheck` passed; `dart pub publish --dry-run` produced a 127 KB archive with one expected `homepage`/`repository` warning.
- risky: no real pub.dev publish, Worker deploy, push, Android/iOS build or physical-device run was performed. The repository URL is still 404, so `repository`/`issue_tracker` remain TODO and one publish-dry-run warning is expected.
- next: publish `maadelat` only after a reachable public repository exists; keep the AI runtime read-only with respect to the approved catalogue.

### Gemini 2.5 Flash AI proxy (done, committed as `3ca15ea` and docs `8c1c619`; not deployed)

- done: the Worker now calls Gemini `generateContent` with the model pinned once in `src/env.ts` (`GEMINI_MODEL = 'gemini-2.5-flash'`). The key is read from the Worker Secret `GEMINI_API_KEY` and sent only in the `x-goog-api-key` header; neither the key nor a model override exists in Flutter, `.env` or `wrangler.toml`.
- done: `ask` and `refs` modes map to `systemInstruction`/`contents`, and `refs` sets `responseMimeType: "application/json"` before the existing local reference sanitising. Astronomy mode runs Gemini function calling over the unchanged 25-tool whitelist with the eight-call and 25-second caps; every number still comes from the deterministic tool row, never from the model.
- done: `README.md`, `AGENTS.md`, `OPENCODE_TASK.md`, `docs/ASTRONOMY.md`, `docs/CONTENT_RULES.md`, the Worker README and app copy were reconciled; a repository-wide search finds no remaining Anthropic/Claude reference, and `.gitignore` now excludes stray `GoogleService-Info.plist`/`google-services.json` files.
- verified: Worker `npm test` (**15/15**), `npm run typecheck` and `npx wrangler deploy --dry-run`; app `dart format .` (0 changed), `flutter analyze` (No issues found!) and full `flutter test` (**164/164**) on Flutter 3.50.1 / Dart 3.14.0.
- risky: the Worker is still undeployed, so no request has reached the real Gemini endpoint; live model behaviour, edge rate limiting, quota/budget alerts and provider terms remain release-time checks.
- next: deploy with `npx wrangler secret put GEMINI_API_KEY`, then exercise `ask`, `refs` and `astronomy` against the live endpoint.

### Worker abuse hardening (done, committed as `e2d2292`; not deployed)

- done: the Worker now reads request bodies with a 12 KB cap, requires a 5–1500 character question with collapsed whitespace and no control characters, rejects unknown `mode` values, and bounds ayah/hadith reference arrays. Astronomy tool calls and the Gemini request share a 20-second abort deadline; astronomy quota exhaustion maps to 429 and provider deadline/quota failures map to explicit 504/429 instead of a generic 502.
- done: `Cache-Control: no-store` and `X-Content-Type-Options: nosniff` are set on JSON responses. An optional `RATE_LIMITER` binding enforces 30 requests per 60 seconds per IP when configured; `wrangler deploy --dry-run` accepts the binding. The Flutter client treats 504 as `TimeoutFailure` and caps ask input at 1500 characters.
- verified: Worker `npm test` (**24/24**), `npm run typecheck` and `npx wrangler deploy --dry-run --outdir dist` passed. App-side contract changes were re-verified with `dart format .`, `flutter analyze` (No issues found!) and full `flutter test` (**164/164**).
- risky: no Worker deploy, real Gemini call or `GEMINI_API_KEY` secret was performed. Production rate-limit values, Cloudflare WAF/budget alerts and provider quota behaviour still need release-time verification.
- next: deploy the Worker with the chosen rate-limit namespace, set the secret at the platform, then exercise `ask`, `refs` and `astronomy` against the live endpoint.

### Noor brand identity (done; not deployed)

- done: the dropped-in brand pack was integrated as local resources. `NoorTheme.light()/dark()` is applied in `lib/app.dart`, UI colours in screens now come from `Theme.of(context).colorScheme`, Quran glyphs use `NoorText.quran`, and Tajawal plus AmiriQuran are declared in `pubspec.yaml` with their OFL notice in `assets/fonts/FONTS_LICENSE.md`. The `icon/**` pack is excluded from the Dart analyzer; its theme file was copied into `lib/core/theme/noor_theme.dart` with the project's Material import.
- done: launcher icons and native splash are generated from `assets/brand/` with `flutter_launcher_icons 0.14.4` and `flutter_native_splash 2.4.8`; Android/iOS display names are `نور`, and all three notification schedulers use the bundled `ic_stat_noor` drawable. Settings links to new About and Sources screens; sources show fonts, their licence and astronomy attributions.
- verified: `dart format .` (0 changed), `flutter analyze` (No issues found!), full `flutter test` (**168/168**, including new branding contrast/logo/licence tests), Worker `npm test` (**24/24**), `npm run typecheck`, `wrangler deploy --dry-run` and `git diff --check` (exit 0). `flutter build apk --debug` succeeded after icon/splash generation.
- risky: no physical-device or iOS/macOS verification; notification delivery, launcher/splash appearance and RTL typography on a real device still need release-time review. No deployment or secret was used.

### Multi-provider AI layer (done; not deployed)

- done: `LlmProvider.generate(messages, tools?, jsonSchema?)` with Gemini REST (`gemini-3.5-flash-lite`) → Workers AI (`@cf/zai-org/glm-4.7-flash`, `AI` binding) → optional Anthropic (`claude-haiku-5-5`, only when its secret exists). A 429/quota response, timeout or invalid output moves to the next provider; all failures return `503 {code:'AI_UNAVAILABLE'}` without forwarding provider bodies, and missing configuration returns `503 {code:'AI_NOT_CONFIGURED'}`.
- done: one shared prompt and validation layer for every provider: no model-authored religious text, app-rendered fixed disclaimers, 4000-char answer / 8000-char refs / 4000-char astronomy explanation limits and a source-claim guard. The astronomy tool loop is provider-neutral with the unchanged 8-call/25-second caps; every displayed number still comes from deterministic tool rows.
- done: 24-hour answer cache keyed by a SHA-256 hash of `mode|normalized question|model pins`, plus hashed per-device and global daily counters (KV `AI_CACHE`/`AI_LIMITS` when bound, Cache API otherwise). The app stores a random 32-hex device ID and sends it in `X-Device-ID`; invalid or missing IDs map to `unknown`. No question text, device ID or location is used as a storage key, and the counter store fails closed.
- done: Flutter maps both Worker codes before generic status handling, shows exactly `ميزة الذكاء الاصطناعي غير متاحة الآن، حاول لاحقًا`, and displays `أسئلتك في ميزة الذكاء الاصطناعي تُرسل إلى مزوّد خارجي (Google أو Cloudflare) لمعالجتها` in Settings and About. `AppConstants.aiModel` is now `gemini-3.5-flash-lite`. The 12 KB body cap, question window and per-IP `RATE_LIMITER` are unchanged.
- verified: Worker `npm test` (**35/35**, including 429/timeout/invalid-JSON fallback, all-providers-failed, hashed cache reuse, and device/global daily limits), `npm run typecheck`, `npx wrangler deploy --dry-run --outdir dist` (AI binding, model pins and limit vars shown; no publish). App `/verify` with the Flutter 3.50.1 SDK: `flutter pub get`, `dart format .` (3 files formatted), `flutter analyze` (No issues found!), full `flutter test` (**173/173**, including 5 new client-contract tests). `git diff --check` exit 0.
- risky: the Worker is still undeployed; no live provider call, `GEMINI_API_KEY` Secret or `AI` binding was created. Workers AI function-calling quality and Anthropic output still need live verification; KV bindings are optional and currently unset.
- next: set `GEMINI_API_KEY` and attach the `AI` binding on the platform, then check quota/budget alerts and all three modes at release time.

### Cinematic astronomy redesign — Stage A (common design system)

- done: added a single astronomy palette (`lib/astronomy/presentation/design/sky_palette.dart`) using the night gradient `#081530 → #0B1B3A`, gold/teal identity accents, and colour-plus-icon evidence tags; no default gray cards.
- done: added `SkyBackground` with fixed-seed stars and slow twinkle that stops under Reduce Motion, plus `SectionHeader`, `StatChip`, `SourceBadge`, `EvidenceTag`, hand-written shimmer/empty/error+retry states, and `RepaintBoundary`/cached painter state for heavy drawings.
- done: Arabic-Indic digits are the default through `SkyNumerals`/`intl`; Settings now stores the choice in `AppPrefs` and applies it immediately, while startup restores it without delaying first paint.
- done: `test/astronomy/design_system_test.dart` covers numeral switching, RTL, 48dp retry targets, source/evidence semantics, and frozen stars under `disableAnimations`.
- verified: `/verify` (`flutter pub get`, `dart format .` 0 changed, `flutter analyze` No issues found!, full `flutter test` **181/181** passed) on Flutter 3.50.1 / Dart 3.14.0.
- risky: golden images and per-screen 200% font/contrast review are still pending in stages B–E; no device or iOS run was performed.
- next: stage B — «سماء اليوم» moon hero, solar/lunar arcs, visible-object cards, and entrance motion.

### Cinematic astronomy redesign — Stage B («سماء اليوم»)

- done: rebuilt the dashboard as a night-sky composition: compact observing header with local times/source, a drawn moon disc driven only by engine illumination and elongation sign, phase name, approximate age derived from signed elongation, phase angle and elongation chips, and a drawn solar/lunar day arc with rise/noon/set markers.
- done: visible-object cards now use typed colour-plus-shape markers, explicit «القدر: غير متاح في البيانات المحلية» wording instead of invented magnitudes, lunar-proximity labels only when the engine returned a conjunction, and a short 240–320 ms staggered entrance that freezes under Reduce Motion.
- done: `SkyMoonPainter` and `SkyDayArcPainter` cache `Paint` objects and sample paths once; canvases sit inside `RepaintBoundary`, carry Arabic semantics, and use no external images or new packages. All numbers pass through `SkyNumerals`.
- done: five golden images in `test/astronomy/goldens/` pin new/crescent/quarter/gibbous/full terminator geometry from illumination alone, plus a repaint test for cached painter state.
- verified: `/verify` (`flutter pub get`, `dart format .` 4 files changed, `flutter analyze` No issues found!, full `flutter test` **187/187** passed) on Flutter 3.50.1 / Dart 3.14.0; existing exact-string widget tests remained green.
- risky: per-screen 200% font scaling, contrast measurement and a device frame-rate run are still pending; the golden images are widget-render snapshots, not pixel-perfect art approval.
- next: stage C — zenithal sky dome, Arabic horizon directions, non-overlapping labels, time scrubber and object bottom sheet.

### Cinematic astronomy redesign — Stage C (sky dome)

- done: replaced the flat map with a zenithal dome painted by `SkyMapPainter`: horizon ring, altitude rings, central zenith mark, Arabic north/east/south/west labels, and engine altitude/azimuth points; below-horizon objects are omitted from the visible dome instead of being drawn outside it.
- done: object names are laid out by `layoutSkyDomeLabels`, which shifts overlapping labels vertically inside the canvas and draws a leader line back to the marker; the same layout is covered by a non-overlap unit test.
- done: a ±6 h / 15-min slider and an «الآن» button recalculate positions through the injected `positionsAt` callback (wired in «سماء اليوم» to the existing `SkyCalculator`); screens without a callback show the fixed snapshot and disable misleading scrubbing.
- done: tapping the canvas or a 48dp object alternative opens a bottom sheet with RA/Dec, altitude/azimuth, distance when present, conservative observing conditions, source and time; all canvas drawings carry semantics and sit in `RepaintBoundary`.
- done: `test/astronomy/sky_dome_test.dart` covers label separation, RTL, 48dp targets, slider callback/time label, bottom-sheet coordinates, and painter/direction source checks.
- verified: full `/verify` (`flutter pub get`, `dart format .` 3 files changed, `flutter analyze` No issues found!, `flutter test` **191/191**) on Flutter 3.50.1 / Dart 3.14.0; the existing exact-string widget tests stayed green.
- risky: 200% font scaling and a device frame-rate measurement are still pending; the equirectatorial fallback remains for snapshots without coordinates.
- next: stage D — vertical event timeline, typed markers, countdown and observing conditions.

### Cinematic astronomy redesign — Stage D (year timeline)

- done: «أحداث السنة» is now a vertical timeline with a painted rail and a distinct marker shape for each event category; shape, colour and an Arabic category chip all identify the type, so colour is never the only cue.
- done: month navigation is a single horizontal strip and the event list is a real `ListView`; short loading/error/empty states live in a bounded scroll box so they cannot overflow small viewports.
- done: a countdown chip, three-line time-precision labels, observing conditions, geographic visibility, verbatim source fields and URL are preserved; the existing exact-choice-chip and local-reminder ID behaviour is unchanged.
- done: tapping a card opens a details sheet with `SkyEventDetailPainter` inside `RepaintBoundary`, plus a 48dp «ذكّرني» action; cards, rail and sheet carry semantics.
- done: `test/astronomy/year_timeline_test.dart` covers typed marker source/colours, RTL timeline, 48dp reminder target, countdown/source text and the detail sheet.
- verified: full `/verify` (`flutter pub get`, `dart format .` 4 files changed, `flutter analyze` No issues found!, `flutter test` **194/194**) on Flutter 3.50.1 / Dart 3.14.0; focused timeline and exact-string widget tests also passed.
- risky: 200% font scaling and real-device notification delivery are still pending; no astronomy data or engine logic was changed.
- next: stage E — birth-sky share card and Egyptian heritage wheel.

### Cinematic astronomy redesign — Stage E (birth card and Egyptian wheel)

- done: `BirthSkyShareCard` captures only computed results inside a `RepaintBoundary` and shares a PNG through the already-declared `share_plus`. It draws the Moon from engine illumination/elongation sign, shows Sun/Moon constellation names only from `SkyEngine.iauConstellationNameAr` with the explicit «فهرس IAU، لا دلالة تنجيمية» note, includes one notable event with its verified source, and renders the fixed disclaimer exactly once after the result. No birth data, interpretation or personal reading is sent anywhere.
- done: `sky_dates.dart` adds Gregorian, explicitly tabular-approximate Hijri, and engine-derived Coptic labels for the card. The Hijri label always says «تقويمي تقريبي» and is documented as civil-tabular, not moon sighting or an official calendar.
- done: the Egyptian heritage screen now paints `SkyCalendarWheelPainter` (twelve Coptic months, four colour-plus-label seasons, epagomenal days and the Sothic arc) and `SkySiriusTimelinePainter` (a marker only when `SkyEngine.siriusHeliacalRising` returns an estimate, with its published criterion and source). The catalog's three evidence badges, HTTPS sources, Coptic round-trip and `1461` Sothic text are unchanged.
- done: the new painters cache `Paint` objects, sit in `RepaintBoundary`, carry Arabic semantic descriptions, and use no external images or new packages. No astronomy engine, data or result was changed.
- verified: full `/verify` (`flutter pub get`, `dart format .` 0 changed, `flutter analyze` No issues found!, full `flutter test` **202/202** passed) on Flutter 3.50.1 / Dart 3.14.0; focused card, dates, contrast, golden and exact-string widget tests also passed.

### Cinematic astronomy redesign — quality pass

- done: golden tests pin the five Moon terminator phases and the Coptic calendar wheel; a repaint test pins cached wheel state.
- done: widget tests cover RTL, ≥48dp share target, `Semantics`, `RepaintBoundary`, 200% text scaling for the card and heritage screen, ≥4.5:1 contrast for the astronomy text palette, and the absence of a Sirius marker when no estimate exists.
- risky: the golden images are deterministic widget renders, not art approval on a physical display. Real-device 60fps, full-app 200% font review, notification delivery and the native share sheet remain unverified; no iOS build or run was possible without Xcode and an iOS device/simulator.
- next: keep the remaining device checks as release-time gates; no astronomy engine or data change is pending in this redesign.

### Remaining milestones

- [x] Final gates for the numerics milestone: `/verify` (`dart format .`, `flutter analyze` No issues found!, full `flutter test` **164/164**), Worker `npm test` (**11/11**) and `npm run typecheck`, `npx wrangler deploy --dry-run` and `git diff --check` all passed. An APK debug build was verified in an earlier milestone; no new native build was requested here. No push or deploy was performed.
- [x] `maadelat` gates: `dart analyze` (No issues found!), `dart test -r compact` (**75/75**), export check, review check, example run, `dart doc` (0 warnings/errors) and `dart pub publish --dry-run` (127 KB archive, one expected warning: public `homepage`/`repository` missing).
- [ ] Publish `maadelat` to pub.dev once a reachable public repository URL is available for the `homepage`/`repository` field; keep the placeholder TODOs until then.
- [ ] iOS build/device verification remains untested: no Xcode or iOS device in this environment. Cloudflare rate limiting, live provider quotas and notification delivery on a physical device still need release-time verification.

### English religious-name audit (diagnosis, committed separately)

Exact locations inspected; no files outside this section were changed by the audit.

- `assets/quran/quran-uthmani.json:1` — raw `data.surahs[*]` carries both `englishName` (proper transliteration, e.g. `Al-Faatiha`, `Al-Baqara`, `Aal-i-Imraan`) and `englishNameTranslation` (meaning, e.g. `The Opening`, `The Cow`, `The Family of Imraan`). Generated copies under `build/` are build output, not source.
- `lib/core/models.dart:9,16,24,37,45` — `Surah.englishName` is parsed from raw `englishName` and persisted as `english_name`; `englishNameTranslation` is never read. `lib/core/db.dart:37,150-179` only stores/loads that column.
- `lib/services/quran_service.dart:37-40,52-83` — validates `code/status` and 114 surahs, then `Surah.fromJson`; meaning field is ignored. No translation call here.
- `lib/features/quran/quran_screen.dart:13-22,56-60,130,146,199,232` — list/reader titles use `surahNameAr(...)`; fallback catalog deliberately sets `englishName: ''`. `lib/core/surah_names.dart:31-716,719-722` and `assets/quran/surah_catalog.json:9-692` contain Arabic names only.
- `lib/services/search_service.dart:35-42,58,70-75,125,132-146` — ayah/hadith result titles come from `kSurahCatalog`/`surahNameAr` or `b.arabicName`; meaning-search refs are validated against local keys, not names.
- `lib/features/audio/audio_screen.dart:122-155,266-273,294,355,381-394,778`, `lib/services/audio_handler.dart:7-20,103-111,121`, `lib/services/download_service.dart:274-336`, `lib/core/models.dart:268-320` — reciter/moshaf names come verbatim from `mp3quran.net` `name` fields (Arabic request `language=ar`) or from `kReciterSeeds`; lock-screen `MediaItem.artist` is that source name. No reciter-name translation exists.
- `lib/core/constants.dart:50-78`, `lib/services/hadith_service.dart:24-37,65-99`, `lib/features/hadith/hadith_screen.dart:102-119,164,208,245-291` — hadith books display `arabicName`; `sourceName` (`Sahih Bukhari`, …) is a fallback/source-title field, never a meaning translation. `metadata.name` comes from the edition source.
- `lib/services/ai_service.dart:24-53`, `lib/core/api.dart:116-137` — request body is only `question` plus optional `mode`; the app does not send surah/reciter/book names to the model.
- `server/cloudflare-worker/src/handler.ts:211-230,306-321` — parses only `question`/`mode`; appends system prompt + question. `server/cloudflare-worker/src/llm/prompts.ts:6-24` forbids invented religious names but contains no explicit Latin-transliteration rule. `server/cloudflare-worker/src/llm/validation.ts:14,27-31` rejects Arabic source-claim phrases, not arbitrary English names. `server/cloudflare-worker/src/llm/schema.ts:89-110` and `handler.ts:123-149` allow only book keys/codes in `refs`.
- `lib/features/ask/ask_screen.dart:51,122-143` — displays/copies Worker answer verbatim, so the model could still emit a translated name if the prompt guardrail were disobeyed. `lib/core/l10n.dart:3-64` contains procedural English strings only, no surah/hadith/reciter names.
- `scripts/generate_surah_catalog.ps1:43-58,94-105` and `docs/SURAH_CATALOG.md:3-16` — generated Arabic catalog intentionally excludes both English fields.

Conclusion: the meaning/translation leak is confined to the raw `englishNameTranslation` payload and the unchecked Ask output; the remaining English-looking values are source proper names. Fix direction: derive Latin names from a generated source-backed asset, never from the meaning field, and give the model an explicit proper-name list it may not translate. Source decision: `https://api.quran.com/api/v4/chapters` `name_simple` (chosen by the user) yields the required `Al-Fatihah`/`Al-Baqarah`; its surah 3 spelling is `Ali 'Imran`, documented verbatim rather than hand-edited to `Aal-E-Imran`.

### English religious-name audit (verification)

- done: tests in `test/surah_latin_names_test.dart` assert 114 non-empty Latin names, absence of meaning names such as `The Cow`, surah 2 `Al-Baqarah`, asset/Dart parity, and that `Surah.fromJson` ignores `englishName`/`englishNameTranslation`. `flutter test test/surah_latin_names_test.dart` — 4/4 passed.
- done: Worker `npm run typecheck` passed; `npm test` 35/35 passed with the new prompt assertion for the verbatim transliteration rule and `Al-Baqarah`. Cache key bumped to `ai:answer:v2` so old cached answers cannot bypass the new prompt.
- done (post-session conflict pass): the incomplete concurrent «islamic events / reminders» work was excluded (its files were restored/removed because it contained unverified religious claims and did not compile). Remaining import/syntax conflicts in `lib/features/shell.dart` and `lib/features/prayer/prayer_screen.dart` were fixed.
- verified: `flutter analyze` — No issues found!; full `flutter test` — **219/219** passed, including the 4 new Latin-name tests. `dart format` applied to the touched Dart files.

### Firebase AI Logic migration (opt-in; local verification only)

- done: added a provider abstraction under `lib/services/ai` (`AiProvider`, `WorkerAiProvider`, `FirebaseAiProvider`). Only `ask`/`refs` can switch to Firebase; the astronomy tool loop always uses the Worker.
- done: `NOOR_AI_PROVIDER` is a compile-time flag defaulting to `worker`. `DefaultFirebaseOptions` reads every identifier from `--dart-define`; no keys or project IDs live in Dart or Git. App Check uses Play Integrity on Android and App Attest/DeviceCheck on iOS, with debug providers in debug builds only and no committed debug token.
- done: shared client guard (question/answer limits, refs sanitization, fixed source-claim rejection) and a local 3-second cooldown for both providers.
- verified: `flutter analyze` clean; full `flutter test` passed (see the phase summary for the count); `dart format --set-exit-if-changed` clean.
- not verified here: real-device App Check/Gemini requests and the iOS App Attest capability, because no Android device or macOS/Xcode environment is available. The Worker path remains the default and the rollback.
