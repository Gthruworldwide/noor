/// Public facade for the offline, deterministic astronomy engine.
///
/// Layering: `presentation → data/domain → this engine → astronomia 1.1.1`.
/// This library performs no I/O, reads no clock, and never calls a network
/// service. Every exported function has a documented method, reference,
/// equation and expected accuracy in its source doc comment; tolerances and
/// limits are collected in `docs/ASTRONOMY.md`.
library;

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
