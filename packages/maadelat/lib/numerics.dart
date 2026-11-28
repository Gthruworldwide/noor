/// Pure-Dart numerical core of `maadelat`.
///
/// This entry point intentionally imports only `dart:math`; it can be used
/// without the astronomy modules and never reads the clock, filesystem or
/// network.
library;

export 'src/numerics/constants.dart';
export 'src/numerics/interpolation.dart';
export 'src/numerics/kepler.dart';
export 'src/numerics/kepler_series.dart';
export 'src/numerics/least_squares.dart';
export 'src/numerics/ode.dart';
export 'src/numerics/root_finding.dart';
export 'src/numerics/uncertainty.dart';
