import 'package:test/test.dart';
import 'package:noor_sky/noor_sky.dart';

double _hours(DateTime t) => t.hour + t.minute / 60 + t.second / 3600;

void main() {
  group('Aspect detector', () {
    final detector = AspectDetector(
      bodyCount: 2,
      longitudeAt: (index, t) => index == 0 ? 0.0 : _hours(t) * 15,
      elongationAt: (index, t) => 180 - (_hours(t) - 18).abs() * 15,
      greatestElongationBodies: const [1],
    );

    test(
      'finds conjunction, quadratures, opposition and greatest elongation',
      () {
        final found = detector.findOnLocalDate(DateTime.utc(2026, 6, 15));
        final kinds = found.map((f) => f.kind).toSet();
        expect(kinds, contains(AspectKind.conjunction));
        expect(kinds, contains(AspectKind.quadrature));
        expect(kinds, contains(AspectKind.opposition));
        expect(kinds, contains(AspectKind.greatestElongation));
      },
    );

    test('recomputed geometry and fixed orbs are asserted', () {
      final found = detector.findOnLocalDate(DateTime.utc(2026, 6, 15));
      for (final f in found) {
        expect(f.measuredDeg, inInclusiveRange(0.0, 180.0));
        switch (f.kind) {
          case AspectKind.conjunction:
            expect(f.orbDeg, conjunctionOrbDeg);
          case AspectKind.quadrature:
            expect(f.orbDeg, quadratureOrbDeg);
          case AspectKind.opposition:
            expect(f.orbDeg, oppositionOrbDeg);
          case AspectKind.greatestElongation:
            expect(f.orbDeg, greatestElongationOrbDeg);
        }
      }
      expect(conjunctionOrbDeg, 5);
      expect(quadratureOrbDeg, 3);
      expect(oppositionOrbDeg, 5);
      expect(greatestElongationOrbDeg, 1);
    });

    test('output is sorted and immutable', () {
      final found = detector.findOnLocalDate(DateTime.utc(2026, 6, 15));
      for (var i = 1; i < found.length; i++) {
        expect(
          found[i - 1].utc.isBefore(found[i].utc) ||
              found[i - 1].utc == found[i].utc,
          isTrue,
        );
      }
      expect(() => found.add(found.first), throwsUnsupportedError);
    });
  });
}
