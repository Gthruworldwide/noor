/// Tests the qibla helpers against published worked examples.
library;

import 'package:maadelat/maadelat.dart';
import 'package:test/test.dart';

/// Checks great-circle bearing, distance and their documented limits.
void main() {
  test('Cairo and Yogyakarta bearings match the published examples', () {
    expect(qiblaBearingDeg(30.0444, 31.2357), closeTo(135, 2));
    expect(qiblaBearingDeg(-7.7956, 110.3695), closeTo(295, 1));
  });

  test('Medina distance matches the published example', () {
    expect(distanceToKaabaKm(24.4709, 39.6111), closeTo(338, 2));
  });

  test('qiblaResult carries computation values and HTTPS reference', () {
    final result = qiblaResult(latitudeDeg: 30.0444, longitudeDeg: 31.2357);
    final json = result.toJson();
    expect(json['bearingDeg'], result.bearingDeg);
    expect(json['distanceKm'], result.distanceKm);
    expect(json['reference'], startsWith('https://'));
    expect(meanEarthRadiusKm, closeTo(6371.0088, 1e-9));
  });

  test('invalid coordinates fail explicitly', () {
    expect(() => qiblaBearingDeg(91, 0), throwsArgumentError);
    expect(() => distanceToKaabaKm(0, -181), throwsArgumentError);
    expect(
      () => qiblaResult(latitudeDeg: 0, longitudeDeg: 181),
      throwsArgumentError,
    );
  });
}
