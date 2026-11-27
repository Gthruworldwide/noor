# Progress

## Shipped before the astronomy expansion

- `d9fd567` — optional local identity and daily discovery feed.
- `f8ef175` — approved identity 1.0 decisions and four discovery sections.
- Earlier commits — five-tab RTL shell, prayer times, Quran, audio, hadith, search, Ask worker, first astronomy screens, event catalog and sources documentation.

## Astronomy calculation-first expansion

Append here after each reviewed milestone. Format: **done / risky / next**.

### Engine (done, not yet committed)

- done: pinned `astronomia 1.1.1` facade in `lib/features/astronomy/engine/`; local Espenak–Meeus ΔT, Coptic calendar, IAU constellation lookup and documented JDE overloads; bundled IAU assets with BSD-3-Clause notice and `pubspec.yaml` declarations.
- done: one-time JPL Horizons snapshots in `test/fixtures/` with URL, parameters and fetch timestamps; 26 golden/fixture tests in `test/astronomy/engine_*_test.dart` covering Meeus examples 7.a, 12.a, 15.a, 22.a, 25.a, 47.a, 48.a, 49.a/b, Horizons ecliptic-of-date positions, Coptic round-trips and 88 IAU constellations.
- done: `docs/ASTRONOMY.md` now records equations, references, per-type tolerances, frame caveats and limits; failing a tolerance fails the test rather than weakening it.
- verified: `dart format lib test`, `flutter analyze` (No issues found!), `flutter test test/astronomy/engine_*_test.dart` (26/26 passed) on Flutter 3.50.1 / Dart 3.14.0.
- risky: Horizons RA/Dec uses ICRF while the engine returns true equinox of date; tests therefore compare only ecliptic-of-date columns with a justified ±0.002° tolerance.
- next: commit this engine phase separately, then start the Egyptian heritage catalog/screen.

### Remaining milestones (not started)

- [ ] Egyptian heritage catalog, Coptic calendar and Sothic-cycle screen
- [ ] Year events: monthly browser, type filter, local "ذكّرني"
- [ ] Educational birth sky screen with fixed disclaimer
- [ ] Ask Astronomy strict JSON whitelist through the existing Worker
- [ ] Final gates: format, analyze, test, debug APK, docs, `git status`
