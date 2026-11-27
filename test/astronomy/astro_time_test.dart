import 'package:flutter_test/flutter_test.dart';
import 'package:noor/astronomy/domain/astro_time.dart';

void main() {
  group('AstroTime', () {
    test('يحوّل UTC إلى JD العياري J2000.0', () {
      expect(
        AstroTime.jdFromUtc(DateTime.utc(2000, 1, 1, 12)),
        closeTo(2451545.0, 1e-6),
      );
    });

    test('JD ↔ UTC دون انزلاق اليوم', () {
      const jd = 2460676.5; // 2025-01-01 00:00 UTC
      final utc = AstroTime.utcFromJd(jd);
      expect(utc, DateTime.utc(2025, 1, 1));
      expect(AstroTime.jdFromUtc(utc), closeTo(jd, 1e-6));
    });

    test('ΔT في العصر الحالي قيمة معقولة وموجبة', () {
      final dt = AstroTime.deltaTSeconds(DateTime.utc(2026, 6, 1));
      expect(dt, greaterThan(30));
      expect(dt, lessThan(120));
    });

    test('السنة العشرية تبدأ من بداية السنة', () {
      expect(
        AstroTime.decimalYear(DateTime.utc(2026, 1, 1)),
        closeTo(2026.0, 0.01),
      );
    });
  });
}
