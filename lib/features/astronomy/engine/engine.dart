/// Compatibility barrel for the offline, deterministic astronomy engine.
///
/// New app code should import `sky_engine.dart` and call [SkyEngine] only.
/// This barrel keeps older module imports working during the migration; the
/// engine modules themselves are private implementation details and may change
/// without affecting the facade. No I/O, clock read or network call happens in
/// any of these libraries.
library;

export 'sky_engine.dart';
export 'aspects.dart';
export 'constellations.dart';
export 'coordinates.dart';
export 'coptic.dart';
export 'models.dart';
export 'moon.dart';
export 'planets.dart';
export 'rise_set.dart';
export 'seasons.dart';
export 'sun.dart';
export 'time.dart';
