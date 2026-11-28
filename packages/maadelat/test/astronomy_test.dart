/// Tests injected-provider aspects, documented astronomy equations and IAU data.
library;

import 'dart:math' as math;

import 'package:maadelat/maadelat.dart';
import 'package:test/test.dart';

/// Exercises the astronomy helpers without reading the clock or ephemerides.
void main() {
  test('spherical separation and parabolic peak are exact on simple cases', () {
    expect(angularSeparationDeg(0, 0, 90, 0), closeTo(90, 1e-9));
    expect(angularSeparationDeg(0, 0, 0, 0), closeTo(0, 1e-9));
    final peak = parabolicPeak(1, 3, 1);
    expect(peak.offset, closeTo(0, 1e-12));
    expect(peak.value, closeTo(3, 1e-12));
  });

  test('aspect detector finds all four documented configurations', () {
    final detector = AspectDetector(
      bodyCount: 2,
      longitudeAt: (index, utc) {
        if (index == 0) return 0;
        final hour = utc.toUtc().hour + utc.toUtc().minute / 60;
        return (hour * 15) % 360;
      },
      elongationAt: (index, utc) {
        final hour = utc.toUtc().hour + utc.toUtc().minute / 60;
        return 20 + 10 * math.sin(2 * math.pi * hour / 24);
      },
      greatestElongationBodies: const <int>[1],
      longitudeStep: const Duration(minutes: 30),
      elongationStep: const Duration(minutes: 30),
    );
    final found = detector.findOnLocalDate(DateTime(2026, 6, 15));

    for (final kind in const <AspectKind>[
      AspectKind.conjunction,
      AspectKind.quadrature,
      AspectKind.opposition,
    ]) {
      expect(
        found.where((finding) => finding.kind == kind),
        isNotEmpty,
        reason: 'Missing $kind',
      );
    }
    final maxima = found
        .where((finding) => finding.kind == AspectKind.greatestElongation)
        .toList();
    expect(maxima, hasLength(1));
    expect(maxima.single.measuredDeg, closeTo(30, 0.5));
    expect(maxima.single.orbDeg, greatestElongationOrbDeg);
    expect(found.first.utc.isBefore(found.last.utc), isTrue);
  });

  test('display orbs are fixed and explicit', () {
    expect(conjunctionOrbDeg, 5);
    expect(quadratureOrbDeg, 3);
    expect(oppositionOrbDeg, 5);
    expect(greatestElongationOrbDeg, 1);
  });

  test('greatest-elongation and synodic equations match published ranges', () {
    expect(
      circularGreatestElongationDeg(inferiorOrbitAu: 0.387),
      closeTo(22.8, 0.5),
    );
    expect(
      circularGreatestElongationDeg(inferiorOrbitAu: 0.723),
      inInclusiveRange(45, 47),
    );
    expect(
      synodicPeriodDays(planetPeriodDays: 224.7, earthPeriodDays: 365.256363),
      closeTo(584, 2),
    );
    expect(
      () => circularGreatestElongationDeg(inferiorOrbitAu: 1.2),
      throwsArgumentError,
    );
    expect(() => synodicPeriodDays(planetPeriodDays: 0), throwsArgumentError);
  });

  test('IAU catalog loads 88 constellations with Arabic names', () {
    final catalog = ConstellationCatalog.standard();
    expect(catalog.length, 88);
    expect(catalog.abbreviationAt(raDeg: 83, decDeg: 7), 'Ori');
    expect(catalog.arabicNameAt(raDeg: 83, decDeg: 7), 'الجبار');
    expect(catalog.displayNameAt(raDeg: 83, decDeg: 7), 'كوكبة الجبار (Ori)');
    expect(catalog.abbreviationAt(raDeg: 0, decDeg: 90), 'UMi');
    expect(catalog.abbreviationAt(raDeg: 0, decDeg: -90), 'Oct');
  });
}
