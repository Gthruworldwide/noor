/// Pure-Dart unified formula catalogue with deterministic astronomy, ancient
/// Egyptian civil calendar and qibla geometry helpers.
///
/// All heavy ephemeris algorithms are delegated to the public modules of
/// `astronomia 1.1.1`; this package never imports `astronomia/src`. Prayer
/// times remain the responsibility of `adhan_dart` and Coptic conversion is
/// performed by `kiahk` inside the NOOR app only.
///
/// Example:
/// ```dart
/// import 'package:maadelat/maadelat.dart';
///
/// final bearing = qiblaBearingDeg(30.0444, 31.2357);
/// final rows = FormulaRegistry.instance.search('قبلة');
/// // 20 July 139 CE Julian = 19 July 139 CE proleptic Gregorian.
/// final civil = EgyptianCivilCalendar.censorinus().fromDateTime(
///   DateTime.utc(139, 7, 19),
/// );
/// ```
library;

// The dependency-free numerical core is exported first so it remains usable
// on its own without any ephemeris module.
export 'numerics.dart';

export 'src/astronomy/aspects.dart';
export 'src/astronomy/iau_constellations.dart';
export 'src/egypt/civil_calendar.dart';
export 'src/egypt/sirius.dart';
export 'src/egypt/sothic.dart';
export 'src/formula.dart';
export 'src/formula_export.dart';
export 'src/formulas.dart';
export 'src/islamic/qibla.dart';
export 'src/registry.dart';
