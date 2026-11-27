/// اختبارات الأوضاع الهندسية المحلية في يوم الميلاد.
/// الأرقام هنا تُقارن بالهندسة نفسها، ولا تُستخدم للتنجيم أو التفسير الشخصي.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/astronomy/engine/engine.dart';

double _longitudeAt(SkyBodyId body, DateTime utc) {
  switch (body) {
    case SkyBodyId.sun:
      return sunPositionAtUtc(utc).eclipticLongitudeDeg;
    case SkyBodyId.moon:
      return moonPositionAtUtc(utc).eclipticLongitudeDeg;
    default:
      return planetPositionAtUtc(body, utc).eclipticLongitudeDeg;
  }
}

double _wrappedDelta(SkyBodyId first, SkyBodyId second, DateTime utc) {
  final delta = (_longitudeAt(first, utc) - _longitudeAt(second, utc)) % 360;
  return (delta > 180 ? delta - 360 : delta).abs();
}

void main() {
  group('aspectsOnLocalDate', () {
    test('يستخدم نطاقات العرض الموثّقة دون توسيعها', () {
      expect(conjunctionOrbDeg, 5);
      expect(quadratureOrbDeg, 3);
      expect(oppositionOrbDeg, 5);
      expect(greatestElongationOrbDeg, 1);
    });

    test('اقتران الشمس والقمر يظهر في كل تواريخ المحاق المحسوبة', () {
      final newMoons = moonPhaseEventsInYear(2027)
          .where((event) => event.kind == MoonPhaseEventKind.newMoon)
          .take(4);
      for (final event in newMoons) {
        final local = event.utc.toLocal();
        final aspects = aspectsOnLocalDate(
          DateTime(local.year, local.month, local.day),
        );
        expect(
          aspects.any(
            (a) =>
                a.first == SkyBodyId.sun &&
                a.second == SkyBodyId.moon &&
                a.kind == SkyAspectKind.conjunction,
          ),
          isTrue,
          reason: 'new moon ${event.utc.toIso8601String()}',
        );
      }
    });

    test('كل وضع معروض مطابق للهندسة ونطاق العرض', () {
      final dates = <DateTime>[
        for (final event in moonPhaseEventsInYear(
          2027,
        ).where((e) => e.kind == MoonPhaseEventKind.newMoon))
          DateTime(event.utc.year, event.utc.month, event.utc.day),
        DateTime(2027, 3, 10),
        DateTime(2027, 6, 15),
        DateTime(2027, 9, 20),
        DateTime(2027, 12, 20),
      ];
      final aspects = <SkyAspect>[
        for (final date in dates) ...aspectsOnLocalDate(date),
      ];
      expect(aspects, isNotEmpty);
      for (final aspect in aspects) {
        expect(
          aspect.measuredDeg,
          greaterThanOrEqualTo(0),
          reason: aspect.toJson().toString(),
        );
        if (aspect.kind == SkyAspectKind.greatestElongation) {
          final minimum = aspect.first == SkyBodyId.mercury ? 10.0 : 30.0;
          expect(aspect.measuredDeg, greaterThanOrEqualTo(minimum));
          expect(aspect.measuredDeg, lessThanOrEqualTo(180));
          continue;
        }
        final geometry = _wrappedDelta(aspect.first, aspect.second, aspect.utc);
        final target = switch (aspect.kind.targetDeg) {
          0 => 0.0,
          90 => 90.0,
          _ => 180.0,
        };
        expect(
          (geometry - target).abs(),
          lessThanOrEqualTo(aspect.orbDeg + 1e-6),
          reason:
              '${aspect.kind.wireId} ${aspect.first.wireId}-${aspect.second.wireId}',
        );
        expect(
          (geometry - aspect.measuredDeg).abs(),
          lessThan(1e-6),
          reason: 'measuredDeg must be the computed value, not a narrative',
        );
      }
    });

    test('التربيع يُكتشف في الاتجاهين +90° و−90°', () {
      final aspects = aspectsOnLocalDate(DateTime(2027, 3, 10));
      for (final aspect in aspects.where(
        (a) => a.kind == SkyAspectKind.quadrature,
      )) {
        final delta =
            (_longitudeAt(aspect.first, aspect.utc) -
                _longitudeAt(aspect.second, aspect.utc)) %
            360;
        final wrapped = delta > 180 ? delta - 360 : delta;
        expect(
          wrapped.abs(),
          closeTo(90, aspect.orbDeg + 1e-6),
          reason: 'quadrature must be a real 90° longitude difference',
        );
      }
    });
  });
}
