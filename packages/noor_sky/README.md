# noor_sky

Pure-Dart support algorithms for the NOOR astronomy facade. The package adds
only what `astronomia 1.1.1` does not expose: Coptic/Egyptian civil calendar
conversion, documented Sirius heliacal-rising criteria, an embedded IAU
constellation-boundary catalog, and a geometric aspect detector with fixed
educational orbs.

**No Meeus series are reimplemented here.** All ephemeris math is delegated to
`astronomia` through public `package:astronomia/<module>.dart` exports; this
package never imports `astronomia/src/`.

## Installation

```yaml
dependencies:
  noor_sky: ^0.1.0
```

## API catalog

| API | Purpose | Reference |
|---|---|---|
| `CopticDate`, `copticFromGregorian`, `gregorianFromCoptic`, `copticFromJd`, `copticYearStartJd`, `isCopticLeapYear`, `sothicCycleProgress` | Exact integer-day Gregorian ↔ Coptic ↔ ancient Egyptian civil conversion; seasons and epagomenal days included | Alexandrian civil calendar; UCL Digital Egypt; https://en.wikipedia.org/wiki/Coptic_calendar |
| `HeliacalCriterion`, `siriusHeliacalRising`, `siriusEquatorialAtEpoch`, `HeliacalEstimate` | Documented first-visibility estimate for Sirius/Sopdet at Memphis/Cairo latitudes; proper motion + precession through `precess.position` | Gautschy (Basel) and IMCCE/Paris Observatory, URLs in the source doc comments |
| `ConstellationCatalog.standard`, `ConstellationCatalog.fromJson` | 88 IAU boundaries, Arabic/Latin labels, RA-seam-safe point-in-polygon lookup | d3-celestial (BSD-3-Clause), see `THIRD_PARTY_NOTICES.md` |
| `AspectDetector`, `AspectFinding`, `AspectKind`, fixed orb constants | Geocentric conjunction/quadrature/opposition root search and greatest-elongation maximum with documented presentation windows | Meeus ch. 25, 32–33, 36; orbs are educational, not observational |

## Quick start

```dart
import 'dart:convert';
import 'package:noor_sky/noor_sky.dart';

void main() {
  // 1742-01-01 Coptic = 2025-09-11 Gregorian.
  final coptic = copticFromGregorian(DateTime.utc(2025, 9, 11));
  print('$coptic ${coptic.seasonAr}');

  final catalog = ConstellationCatalog.standard();
  print(catalog.length); // 88
  print(catalog.displayNameAt(raDeg: 83, decDeg: 7));

  final rising = siriusHeliacalRising(
    year: 2026,
    latitudeDeg: cairoLatitudeDeg,
    criterion: HeliacalCriterion.gautschyLowerEgypt,
  );
  print(rising?.toJson());

  final detector = AspectDetector(
    bodyCount: 2,
    longitudeAt: (i, t) => i == 0 ? 0.0 : (t.hour * 15.0),
    elongationAt: (i, t) => (t.hour * 15.0).abs(),
    greatestElongationBodies: const [1],
  );
  print(detector.findOnLocalDate(DateTime(2026, 6, 15)).length);
}
```

See [`example/main.dart`](example/main.dart) for a runnable version.

## Safety and scope

- IAU constellation names only; no zodiac signs, personality, luck, health,
  future or compatibility output.
- Heliacal-rising results are labelled educational estimates. Ancient ΔT,
  atmospheric transparency and historical proper-motion uncertainty make a
  nightly visibility promise impossible.
- Aspect orbs are fixed presentation windows. They are not observational
  tolerances and carry no interpretive meaning.
- All functions are deterministic: no wall-clock reads, no network calls and no
  locale-dependent formatting inside calculations.

## Development data

`lib/src/data/iau_*_data.dart` was generated from the NOOR app's reviewed
`assets/astronomy/iau_constellation_*.json` snapshot (fetched 2026-11-27) by
`tool/embed_iau_data.mjs`. The BSD-3-Clause notice is preserved verbatim in
`THIRD_PARTY_NOTICES.md`.

```bash
dart pub get
dart analyze
dart test
dart run example/main.dart
```

## Publishing checklist

`dart pub publish --dry-run` validates the archive and finds one remaining
recommendation: add a public `homepage`/`repository` URL to `pubspec.yaml`.
The NOOR git `origin` is not publicly readable, so no URL is invented here.
Set it to the public source tree before `dart pub publish`; no code change is
needed for that step. The dependency range on `astronomia` is `^1.1.1` so the
package can coexist with other consumers, while the NOOR app itself pins
`astronomia: 1.1.1` exactly.
