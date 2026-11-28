/// Pure-Dart support algorithms used by the NOOR astronomy facade.
///
/// This package deliberately does not implement Meeus series itself: all
/// ephemeris algorithms are delegated to `astronomia 1.1.1` through its public
/// `lib/<module>.dart` exports. The package adds only the civil-calendar,
/// visibility-criterion, IAU-boundary and aspect-detection layers missing from
/// that dependency.
///
/// Example:
/// ```dart
/// import 'package:noor_sky/noor_sky.dart';
///
/// final coptic = copticFromGregorian(DateTime.utc(2025, 9, 11));
/// final orion = ConstellationCatalog.standard().abbreviationAt(
///   raDeg: 83,
///   decDeg: 7,
/// );
/// ```
library;

export 'src/aspects.dart';
export 'src/coptic_calendar.dart';
export 'src/heliacal.dart';
export 'src/iau_constellations.dart';
