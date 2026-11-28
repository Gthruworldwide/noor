/// The app-facing facade must cover every calculation the UI needs and must
/// remain the only bridge from app code to the pinned Meeus dependency.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/features/astronomy/engine/sky_engine.dart';

void main() {
  group('SkyEngine facade', () {
    test('app code never imports astronomia or its private src files', () {
      final appFiles = <File>[];
      for (final entity in Directory(
        'lib/astronomy',
      ).listSync(recursive: true)) {
        if (entity is File && entity.path.endsWith('.dart')) {
          appFiles.add(entity);
        }
      }
      for (final file in appFiles) {
        final source = file.readAsStringSync();
        expect(
          source.contains('package:astronomia'),
          isFalse,
          reason: '${file.path} must call SkyEngine only',
        );
      }
      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is File && entity.path.endsWith('.dart')) {
          expect(
            entity.readAsStringSync().contains('package:astronomia/src'),
            isFalse,
            reason: '${entity.path} may not import private astronomia files',
          );
        }
      }
    });

    test('astronomy dependencies stay behind the facade', () {
      final directDependency = RegExp(
        r'^\s*(?:import|export)\s+[\x27\x22]package:(astronomia|maadelat|kiahk|noor_sky)',
        multiLine: true,
      );
      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final path = entity.path.replaceAll(r'\', '/');
        final match = directDependency.firstMatch(entity.readAsStringSync());
        if (match == null) continue;
        final package = match.group(1);
        expect(
          package,
          isNot('noor_sky'),
          reason: '$path still imports the superseded package',
        );
        expect(
          path.startsWith('lib/features/astronomy/engine/'),
          isTrue,
          reason: '$path imports $package outside the engine facade',
        );
      }
    });

    test(
      'body position, separation and elongation are facade calculations',
      () {
        final when = DateTime.utc(2027, 3, 10);
        final sun = SkyEngine.bodyPosition(SkyBodyId.sun, when);
        final mars = SkyEngine.bodyPosition(SkyBodyId.mars, when);
        expect(sun.raHours, inRange(0, 24));
        expect(mars.decDeg, inRange(-90, 90));
        final separation = SkyEngine.angularSeparationDeg(
          SkyBodyId.sun,
          SkyBodyId.mars,
          when,
        );
        expect(separation, inRange(0, 180));
        expect(SkyEngine.elongationDeg(SkyBodyId.mars, when), separation);
      },
    );

    test('aspect search finds the Sun–Moon conjunction on a new-Moon date', () {
      final newMoon = SkyEngine.moonPhaseTimes(2027)
          .firstWhere((event) => event.kind == MoonPhaseEventKind.newMoon);
      final aspects = SkyEngine.searchAspects(
        DateTime(
          newMoon.utc.toLocal().year,
          newMoon.utc.toLocal().month,
          newMoon.utc.toLocal().day,
        ),
        kinds: {SkyAspectKind.conjunction},
      );
      expect(
        aspects.any(
          (aspect) =>
              aspect.first == SkyBodyId.sun && aspect.second == SkyBodyId.moon,
        ),
        isTrue,
      );
    });

    test('Moon phases, seasons and rise/set are all exposed', () {
      // Four principal phases per synodic month: about 49 per calendar year.
      expect(SkyEngine.moonPhaseTimes(2027).length, inRange(48, 50));
      expect(SkyEngine.equinoxesAndSolstices(2027).length, 4);
      final times = SkyEngine.riseSetTransit(
        body: SkyBodyId.sun,
        utcDate: DateTime.utc(2026, 6, 15),
        latitudeDeg: 30.0444,
        longitudeEastDeg: 31.2357,
      );
      expect(times.riseUtc, isNotNull);
      expect(times.transitUtc, isNotNull);
      expect(times.setUtc, isNotNull);
      expect(times.riseUtc!.isBefore(times.setUtc!), isTrue);
    });

    test('IAU lookup and calendar/heritage helpers are exposed', () {
      expect(SkyEngine.iauConstellation(raDeg: 83, decDeg: 7), 'Ori');
      final coptic = SkyEngine.copticFromGregorian(DateTime.utc(2025, 9, 11));
      expect(coptic.month, 1);
      expect(coptic.day, 1);
      expect(SkyEngine.gregorianFromCoptic(coptic), DateTime.utc(2025, 9, 11));
      expect(SkyEngine.sothicCycleYears, 1461);
      final estimate = SkyEngine.siriusHeliacalRising(
        year: 2026,
        latitudeDeg: 30.0444,
      );
      if (estimate != null) {
        expect(estimate.criterion.sourceUrl, startsWith('https://'));
        expect(estimate.dateUtc.year, 2026);
        expect(estimate.noteAr, contains('لا وعد برؤية'));
      }
    });
  });
}

Matcher inRange(num min, num max) =>
    allOf(greaterThanOrEqualTo(min), lessThanOrEqualTo(max));
