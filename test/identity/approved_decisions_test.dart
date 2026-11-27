import 'package:flutter_test/flutter_test.dart';
import 'package:noor/astronomy/data/astro_store.dart';
import 'package:noor/astronomy/data/astronomy_repository.dart';
import 'package:noor/astronomy/domain/sky_calculator.dart';
import 'package:noor/identity/models/birth_profile.dart';
import 'package:noor/identity/models/identity_models.dart';
import 'package:noor/identity/repositories/identity_repository.dart';
import 'package:noor/identity/services/adaptive_service.dart';
import 'package:noor/identity/services/birth_sky_service.dart';
import 'package:noor/identity/services/identity_classifier.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});

  group('بيانات الميلاد الاختيارية', () {
    test('الهوية الأساسية لا تقبل حقول التنجيم أو التقييم', () {
      for (final key in [
        'birth_date',
        'zodiac',
        'horoscope',
        'compatibility',
        'medical',
        'fortune',
        'score',
        'rank',
        'devotion',
      ]) {
        expect(IdentityClassifier.isForbiddenField(key), isTrue);
      }
      expect(const NoorIdentity().birthProfile, isNull);
      expect(const NoorIdentity().toJson()['birth_profile'], isNull);
    });

    test('التحقق يفرّق بين وقت معروف وتقديري وغير معروف', () {
      final validator = BirthProfileValidator(now: DateTime(2026, 11, 27));
      final unknown = BirthProfile(
        date: DateTime(2000, 1, 31),
        certainty: BirthTimeCertainty.unknown,
        timeZoneName: 'Africa/Cairo',
      );
      expect(validator.validate(unknown), isEmpty);
      expect(unknown.hasUsableTime, isFalse);

      final known = BirthProfile(
        date: DateTime(2000, 1, 31),
        certainty: BirthTimeCertainty.known,
        hour: 21,
        minute: 30,
        timeZoneName: 'Africa/Cairo',
        latitude: 30.0,
        longitude: 31.0,
      );
      expect(validator.validate(known), isEmpty);
      expect(known.hasUsableTime, isTrue);
      expect(known.utcMoment().isUtc, isTrue);

      final invalid = BirthProfile(
        date: DateTime(2030, 1, 1),
        certainty: BirthTimeCertainty.estimated,
        hour: 25,
        minute: 30,
        timeZoneName: 'Not/AZone',
      );
      expect(validator.validate(invalid).length, greaterThanOrEqualTo(3));
    });

    test('حساب سماء الميلاد يستخدم مصدرًا موثّقًا ويعلن القيود', () async {
      final service = BirthSkyService(
        AstronomyRepository(
          calculator: const SkyCalculator(),
          store: InMemoryAstroStore(),
        ),
      );
      final calculation = await service.calculate(
        BirthProfile(
          date: DateTime(2000, 1, 31),
          certainty: BirthTimeCertainty.known,
          hour: 21,
          minute: 30,
          timeZoneName: 'Africa/Cairo',
          latitude: 30.0,
          longitude: 31.0,
        ),
      );
      expect(calculation.result.positions, isNotEmpty);
      expect(calculation.sourceAr, contains('Meeus'));
      expect(calculation.disclaimerAr, contains('لا تُستخدم للاستدلال'));
      expect(calculation.limitationsAr.join(' '), contains('تقريبي'));
      expect(calculation.canDrawChart, isTrue);

      final unknown = await service.calculate(
        BirthProfile(
          date: DateTime(2000, 1, 31),
          certainty: BirthTimeCertainty.unknown,
          timeZoneName: 'Africa/Cairo',
        ),
      );
      expect(unknown.timeNoteAr, contains('لا توجد ساعة ميلاد'));
      expect(
        unknown.limitationsAr.join(' '),
        contains('لا يُعدّ ذلك وقت ميلاد'),
      );
      expect(
        unknown.result.positions.first.altitudeDeg,
        isNull,
        reason: 'بدون إحداثيات لا يُخترع ارتفاع',
      );
    });
  });

  group('التخصيص التكيّفي', () {
    test('مغلق افتراضيًا، ويسجّل فقط بعد الموافقة، ويمكن مسحه', () async {
      final repository = IdentityRepository();
      await repository.reset();
      final service = AdaptiveService(repository);

      var identity = await repository.load();
      expect(identity.adaptive.enabled, isFalse);
      identity = await service.confirmTopic(
        subjectId: 'quran',
        labelAr: 'القرآن',
        sourceScreen: 'test',
      );
      expect(identity.adaptive.signals, isEmpty);

      identity = await service.setEnabled(true);
      identity = await service.confirmTopic(
        subjectId: 'quran',
        labelAr: 'القرآن',
        sourceScreen: 'test',
      );
      expect(identity.adaptive.signals.length, 1);
      expect(identity.adaptive.signals.first.subjectId, 'quran');

      identity = await service.setEnabled(false);
      expect(identity.adaptive.signals, isEmpty);
      expect(identity.adaptive.enabled, isFalse);

      await service.setEnabled(true);
      identity = await service.confirmEvent(
        eventId: 'event-1',
        labelAr: 'حدث',
        sourceScreen: 'test',
      );
      identity = await service.clearHistory();
      expect(identity.adaptive.signals, isEmpty);
      expect(identity.adaptive.enabled, isTrue);
      await repository.reset();
    });
  });
}
