import 'package:flutter_test/flutter_test.dart';
import 'package:noor/astronomy/domain/sky_calculator.dart';
import 'package:noor/astronomy/domain/visibility.dart';
import 'package:noor/astronomy/models/sky_models.dart';

Matcher inRange(double min, double max) =>
    allOf(greaterThanOrEqualTo(min), lessThanOrEqualTo(max));

void main() {
  const calc = SkyCalculator();

  group('SkyCalculator', () {
    test('يحسب تسعة أجرام بإحداثيات صالحة', () {
      final positions = calc.positionsAt(
        atLocal: DateTime.utc(2026, 6, 15, 21),
      );
      expect(positions.length, 9);
      expect(
        positions.map((p) => p.id).toList(),
        equals([
          'sun',
          'moon',
          'mercury',
          'venus',
          'mars',
          'jupiter',
          'saturn',
          'uranus',
          'neptune',
        ]),
      );
      for (final p in positions) {
        expect(p.raHours, inRange(0, 24));
        expect(p.decDeg, inRange(-90, 90));
        expect(p.altitudeDeg, isNull);
        expect(p.azimuthDeg, isNull);
      }
    });

    test('الارتفاع والسمت ضمن المدى الفلكي عند وجود الموقع', () {
      final positions = calc.positionsAt(
        atLocal: DateTime.utc(2026, 6, 15, 21),
        latitude: 30.0444,
        longitude: 31.2357,
      );
      for (final p in positions) {
        expect(p.altitudeDeg!, inRange(-90, 90));
        expect(p.azimuthDeg!, inRange(0, 360));
      }
    });

    test('إحداثيات الراصد تؤثر على alt/az والتحويل الزمني UTC ثابت', () {
      final atLocal = DateTime.utc(2026, 6, 15, 12, 0); // noon UTC
      final cairo = calc.positionsAt(
        atLocal: atLocal,
        latitude: 30.0444,
        longitude: 31.2357,
      );
      final sydney = calc.positionsAt(
        atLocal: atLocal,
        latitude: -33.8688,
        longitude: 151.2093,
      );
      // نفس اللحظة، راصد مختلف => ارتفاع/سمت مختلفان للشمس.
      final sunCairo = cairo.firstWhere((p) => p.id == 'sun');
      final sunSydney = sydney.firstWhere((p) => p.id == 'sun');
      expect(sunCairo.altitudeDeg, isNotNull);
      expect(sunSydney.altitudeDeg, isNotNull);
      expect(
        (sunCairo.altitudeDeg! - sunSydney.altitudeDeg!).abs(),
        greaterThan(10),
      );
      expect(
        (sunCairo.azimuthDeg! - sunSydney.azimuthDeg!).abs(),
        greaterThan(1),
      );

      // تمرير نفس اللحظة كـ DateTime محلي مكافئ (toLocal) يعطي نفس النتيجة
      // لأن الحساب يحول إلى UTC داخليًا.
      final asLocal = atLocal.toLocal();
      final cairoLocal = calc.positionsAt(
        atLocal: asLocal,
        latitude: 30.0444,
        longitude: 31.2357,
      );
      final sunCairoLocal = cairoLocal.firstWhere((p) => p.id == 'sun');
      expect(sunCairoLocal.altitudeDeg!, closeTo(sunCairo.altitudeDeg!, 1e-6));
      expect(sunCairoLocal.azimuthDeg!, closeTo(sunCairo.azimuthDeg!, 1e-6));
    });

    test('إضاءة القمر واسم طوره متسقان مع زاوية الطور', () {
      for (final date in [
        DateTime.utc(2026, 1, 3),
        DateTime.utc(2026, 3, 20),
        DateTime.utc(2026, 7, 4),
        DateTime.utc(2026, 11, 20),
      ]) {
        final info = calc.moonInfoAt(date);
        expect(info.illuminationPercent, inRange(0, 100));
        expect(info.phaseAngleDeg, inRange(0, 180));
        expect(info.elongationDeg, inRange(-180, 180));
        expect(info.nameAr, isNotEmpty);
      }
    });

    test('أسماء الأطوار عند الحدود معروفة وغير تنبؤية', () {
      expect(moonPhaseName(0), 'محاق');
      expect(moonPhaseName(45), 'هلال متزايد');
      expect(moonPhaseName(-45), 'هلال متناقص');
      expect(moonPhaseName(90), 'الربع الأول');
      expect(moonPhaseName(-90), 'الربع الأخير');
      expect(moonPhaseName(180), 'بدر');
    });

    test('شروق القاهرة قبل غروبها في يوم صيفي', () {
      final times = calc.timesForDate(
        localDate: DateTime(2026, 6, 15),
        latitude: 30.0444,
        longitude: 31.2357,
      );
      expect(times.sunrise, isNotNull);
      expect(times.sunset, isNotNull);
      expect(times.sunrise!.isBefore(times.sunset!), isTrue);
      expect(times.sunrise!.hour, inRange(3, 8));
      expect(times.sunset!.hour, inRange(17, 21));
      // الأوقات محلية وليست UTC.
      expect(times.sunrise!.isUtc, isFalse);
      expect(times.solarNoon, isNotNull);
    });

    test('التقاربات الزاوية مرتبة تصاعديًا وبلا اختراع أحداث', () {
      final conjunctions = calc.conjunctionsAt(
        atLocal: DateTime.utc(2026, 6, 15, 21),
        latitude: 30.0444,
        longitude: 31.2357,
      );
      for (final c in conjunctions) {
        expect(c.separationDeg, lessThanOrEqualTo(5.0));
        expect(c.labelAr, contains('تقارب'));
      }
      for (var i = 1; i < conjunctions.length; i++) {
        expect(
          conjunctions[i - 1].separationDeg <= conjunctions[i].separationDeg,
          isTrue,
        );
      }
    });

    test('أطوار القمر القريبة لها مصادر محلية موثّقة', () {
      final events = calc.moonPhaseEvents(localDate: DateTime(2026, 6, 15));
      expect(events, isNotEmpty);
      for (final event in events) {
        expect(event.category, SkyEventCategory.moonPhase);
        expect(event.hasVerifiedSource, isTrue);
        expect(event.sourceKind, SkyEventSourceKind.localCalculation);
        expect(event.visibilityConditionsAr, isNotEmpty);
        expect(event.geographicVisibilityAr, isNotEmpty);
      }
    });

    test('اللقطة تحمل وقت الحساب والمصدر', () {
      final snapshot = calc.snapshot(
        localDate: DateTime(2026, 6, 15),
        observingAtLocal: DateTime(2026, 6, 15, 21),
        latitude: 30.0444,
        longitude: 31.2357,
      );
      expect(snapshot.sourceLabel, kLocalCalculationSource);
      expect(snapshot.calculatedAtUtc.isUtc, isTrue);
      expect(snapshot.positions.length, 9);
      expect(snapshot.timeZoneName, isNotEmpty);
    });

    test('اللقطة تعبر JSON ذهابًا وعودة', () {
      final snapshot = calc.snapshot(
        localDate: DateTime(2026, 6, 15),
        observingAtLocal: DateTime(2026, 6, 15, 21),
        latitude: 30.0444,
        longitude: 31.2357,
      );
      final restored = DailySkySnapshot.fromJson(snapshot.toJson());
      expect(restored.positions.length, snapshot.positions.length);
      expect(restored.moon.nameAr, snapshot.moon.nameAr);
      expect(
        restored.times.sunrise?.toIso8601String(),
        snapshot.times.sunrise?.toIso8601String(),
      );
    });
  });

  group('VisibilityAssessor', () {
    test('تحت الأفق ثم ضوء النهار ثم الشفق ثم سماء مظلمة', () {
      expect(
        VisibilityAssessor.assess(altitudeDeg: -1, sunAltitudeDeg: -20),
        ObservationQuality.belowHorizon,
      );
      expect(
        VisibilityAssessor.assess(altitudeDeg: 20, sunAltitudeDeg: 2),
        ObservationQuality.daylight,
      );
      expect(
        VisibilityAssessor.assess(altitudeDeg: 20, sunAltitudeDeg: -8),
        ObservationQuality.twilightPossible,
      );
      expect(
        VisibilityAssessor.assess(altitudeDeg: 30, sunAltitudeDeg: -15),
        ObservationQuality.darkSkyPossible,
      );
    });

    test('الجرم المنخفض لا يُوصف بفرصة رصد في سماء مظلمة', () {
      final quality = VisibilityAssessor.assess(
        altitudeDeg: 5,
        sunAltitudeDeg: -18,
      );
      expect(quality, ObservationQuality.twilightPossible);
      expect(VisibilityAssessor.labelAr(quality), contains('محتملة'));
    });

    test('القيم الحدية لا تخرج عن التصنيف', () {
      for (final alt in <double>[-90, 0, 45, 90]) {
        for (final sunAlt in <double>[-90, -12, -6, 0, 90]) {
          expect(
            VisibilityAssessor.assess(altitudeDeg: alt, sunAltitudeDeg: sunAlt),
            isA<ObservationQuality>(),
          );
        }
      }
    });
  });

  group('SkyEvent guardrails', () {
    test('يرفض الحدث ذا الرابط غير المشفر', () {
      final event = SkyEvent(
        id: 'x',
        category: SkyEventCategory.eclipse,
        nameAr: 'كسوف',
        startsAtLocal: DateTime(2026),
        visibilityConditionsAr: 'شرط',
        geographicVisibilityAr: 'منطقة',
        sourceKind: SkyEventSourceKind.nasaCatalog,
        sourceName: 'NASA',
        sourceUrl: 'http://example.com',
      );
      expect(event.hasVerifiedSource, isFalse);
    });

    test('يقبل الحساب المحلي الموثّق باسم الخوارزمية', () {
      final event = SkyEvent(
        id: 'x',
        category: SkyEventCategory.moonPhase,
        nameAr: 'بدر',
        startsAtLocal: DateTime(2026),
        visibilityConditionsAr: 'شرط',
        geographicVisibilityAr: 'منطقة',
        sourceKind: SkyEventSourceKind.localCalculation,
        sourceName: kLocalCalculationSource,
      );
      expect(event.hasVerifiedSource, isTrue);
    });
  });
}
