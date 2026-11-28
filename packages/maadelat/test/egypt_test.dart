/// Tests the 365-day civil calendar, Sirius criterion and Sothic model.
library;

import 'package:maadelat/maadelat.dart';
import 'package:test/test.dart';

/// Exercises the Egyptian helpers with their documented provenance intact.
void main() {
  final calendar = EgyptianCivilCalendar.censorinus();

  test('twelve 30-day months and five epagomenal days round-trip', () {
    final epochDate = calendar.fromJd(censorinus139Epoch.julianDay);
    expect(epochDate.year, 1);
    expect(epochDate.month, 1);
    expect(epochDate.day, 1);
    expect(epochDate.seasonAr, egyptianSeasonsAr.first);
    expect(epochDate.monthNameAr, egyptianMonthNamesAr.first);
    expect(epochDate.noteAr, modelEstimateNoteAr);
    expect(epochDate.toJson()['epoch'], censorinus139Epoch.toJson());
    expect(censorinus139Epoch.confidence, EpochConfidence.medium);

    expect(calendar.fromJd(censorinus139Epoch.julianDay + 120).month, 5);
    expect(calendar.fromJd(censorinus139Epoch.julianDay + 360).month, 13);
    final fifthEpagomenal = calendar.fromJd(censorinus139Epoch.julianDay + 364);
    expect(fifthEpagomenal.isEpagomenal, isTrue);
    expect(fifthEpagomenal.day, 5);
    expect(fifthEpagomenal.epagomenalNameAr, epagomenalDayNamesAr.last);
    expect(calendar.fromJd(censorinus139Epoch.julianDay + 365).year, 2);

    for (var offset = 0; offset < 365; offset++) {
      final date = calendar.fromJd(censorinus139Epoch.julianDay + offset);
      expect(calendar.toJd(date), censorinus139Epoch.julianDay + offset);
    }
  });

  test('historical DateTime input uses the proleptic Gregorian equivalent', () {
    // 20 July 139 CE Julian is 19 July 139 CE proleptic Gregorian in Dart.
    final date = calendar.fromDateTime(DateTime.utc(139, 7, 19));
    expect(date.year, 1);
    expect(date.month, 1);
    expect(date.day, 1);
    expect(
      () => calendar.fromJd(censorinus139Epoch.julianDay - 1),
      throwsArgumentError,
    );
  });

  test('arcus visionis is adjustable and never widened silently', () {
    final wide = siriusHeliacalRising(
      year: 2026,
      latitudeDeg: cairoLatitudeDeg,
      longitudeEastDeg: cairoLongitudeEastDeg,
      arcusVisionisDeg: 10,
    );
    final narrow = siriusHeliacalRising(
      year: 2026,
      latitudeDeg: cairoLatitudeDeg,
      longitudeEastDeg: cairoLongitudeEastDeg,
      arcusVisionisDeg: 7,
    );
    expect(wide, isNotNull);
    expect(narrow, isNotNull);
    expect(wide!.arcusVisionisDeg, 10);
    expect(narrow!.arcusVisionisDeg, 7);
    expect(wide.sunAltitudeDeg, lessThanOrEqualTo(-10));
    expect(narrow.sunAltitudeDeg, lessThanOrEqualTo(-7));
    expect(wide.starAltitudeDeg, greaterThanOrEqualTo(2));
    expect(wide.noteAr, contains(modelEstimateNoteAr));
    expect(wide.toJson()['noteAr'], contains('قوس الرؤية'));
    expect(
      () => siriusHeliacalRising(year: 2026, latitudeDeg: 60),
      throwsArgumentError,
    );
    expect(
      () => siriusHeliacalRising(
        year: 2026,
        latitudeDeg: cairoLatitudeDeg,
        arcusVisionisDeg: 2,
      ),
      throwsArgumentError,
    );
  });

  test(
    'Sothic drift is arithmetic over an explicitly stated 1461-year cycle',
    () {
      expect(sothicCycleYears, 1461);
      expect(sothicCycleProgress(1462), closeTo(0, 1e-12));
      expect(sothicDriftDays(1), closeTo(0, 1e-12));
      expect(sothicDriftDays(2), closeTo(0.25, 1e-12));
      final drift = sothicDriftForYear(
        year: 2026,
        latitudeDeg: cairoLatitudeDeg,
        longitudeEastDeg: cairoLongitudeEastDeg,
      );
      expect(drift, isNotNull);
      expect(drift!.cycleYears, 1461);
      expect(drift.driftDays, closeTo(sothicDriftDays(2026), 1e-9));
      expect(drift.progress, closeTo(sothicCycleProgress(2026), 1e-9));
      expect(drift.noteAr, modelEstimateNoteAr);
      expect(drift.toJson()['epoch'], censorinus139Epoch.toJson());
    },
  );
}
