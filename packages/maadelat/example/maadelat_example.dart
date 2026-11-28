/// Small deterministic example; reads no clock, filesystem or network.
library;

import 'package:maadelat/maadelat.dart';

/// Prints one computed value from each module and one registry lookup.
void main() {
  final result = qiblaResult(latitudeDeg: 30.0444, longitudeDeg: 31.2357);
  final calendar = EgyptianCivilCalendar.censorinus();
  final epochDate = calendar.fromJd(censorinus139Epoch.julianDay);
  final separation = angularSeparationDeg(0, 0, 90, 0);
  final ids = FormulaRegistry.instance.search('قبلة').map((f) => f.id).toList();

  print('Qibla bearing: ${result.bearingDeg.toStringAsFixed(3)} deg');
  print('Kaaba distance: ${result.distanceKm.toStringAsFixed(1)} km');
  print('Civil epoch date: $epochDate');
  print('Angular separation: ${separation.toStringAsFixed(1)} deg');
  print('Registry search: $ids');
}
