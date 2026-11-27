/// Equinoxes and solstices from Meeus ch. 27.
///
/// Reference: Meeus, *Astronomical Algorithms*, 2nd ed., ch. 27 "Equinoxes and
/// Solstices", eq. 27.1–27.4 and Table 27.C (periodic terms). Delegated to
/// `astronomia 1.1.1`, deterministic and offline.
///
/// Expected accuracy: about one minute for 1951–2050; the polynomial is
/// documented by the source as usable for years -1000…+3000. Outside that
/// interval this wrapper throws rather than returning a guess.
library;

import 'package:astronomia/solstice.dart' as solstice;

import 'models.dart';
import 'time.dart' as time;

/// All four equinoxes/solstices whose UTC instant falls in [year].
List<SeasonEvent> seasonEventsInYear(int year) {
  if (year < -1000 || year > 3000) {
    throw ArgumentError.value(
      year,
      'year',
      'Outside Meeus ch. 27 range -1000..3000',
    );
  }
  final calculators = <({SeasonEventKind kind, double Function(int) calc})>[
    (kind: SeasonEventKind.marchEquinox, calc: solstice.march),
    (kind: SeasonEventKind.juneSolstice, calc: solstice.june),
    (kind: SeasonEventKind.septemberEquinox, calc: solstice.september),
    (kind: SeasonEventKind.decemberSolstice, calc: solstice.december),
  ];
  final result = <SeasonEvent>[];
  for (final entry in calculators) {
    final jde = entry.calc(year);
    result.add(
      SeasonEvent(kind: entry.kind, jde: jde, utc: time.utcFromJde(jde)),
    );
  }
  result.sort((a, b) => a.jde.compareTo(b.jde));
  return result;
}
