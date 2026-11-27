import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/constants.dart';
import 'package:noor/core/prefs.dart';
import 'package:noor/identity/models/identity_models.dart';
import 'package:noor/identity/repositories/identity_repository.dart';
import 'package:noor/identity/services/identity_classifier.dart';
import 'package:noor/identity/services/identity_notification_bridge.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});

  group('تصنيف الهوية', () {
    test('المفضلة لا تقبل إلا معرّفات يختارها المستخدم', () {
      final cleaned = IdentityClassifier.sanitizeFavorites([
        'quran',
        'moonObservation',
        'birth_date',
        ' arbitrary ',
      ]);
      expect(cleaned, {'quran', 'moonObservation'});
      expect(IdentityClassifier.isForbiddenField('BIRTH_DATE'), isTrue);
      expect(IdentityClassifier.isForbiddenField('devotion'), isTrue);
      expect(IdentityClassifier.isForbiddenField('quran'), isFalse);
    });

    test('الحقول الممنوعة لا تُخزّن ولا تُشتق', () {
      final identity = NoorIdentity(
        knowledgeInterests: const {KnowledgeInterest.quran},
        learningLevel: LearningLevel.advanced,
      );
      final json = identity.toJson();
      for (final key in NoorIdentity.forbiddenKeys) {
        expect(json.containsKey(key), isFalse);
      }
      expect(json['learning_level'], 'advanced');
      // الافتراض «لم يختر»، لا مستوى مُنسب إليه دون اختيار.
      expect(const NoorIdentity().learningLevel, isNull);
      expect(const NoorIdentity().toJson()['learning_level'], isNull);
      expect(learningLevelFromId('unknown'), isNull);
    });

    test('القراءة من تخزين مُعدَّل تتجاهل الحقول الممنوعة', () async {
      final prefs = await AppPrefs.instance;
      await prefs.setString(
        IdentityRepository.storageKey,
        jsonEncode({
          'knowledge_interests': ['hadith'],
          'birth_date': '2000-01-01',
          'faith': 'inferred',
          'score': 99,
        }),
      );
      final loaded = await IdentityRepository().load();
      expect(loaded.knowledgeInterests, {KnowledgeInterest.hadith});
      expect(loaded.toJson().containsKey('birth_date'), isFalse);
    });
  });

  group('إعدادات الإشعارات', () {
    test('القنوات مستقلة والافتراض مغلق عدا الصلاة', () {
      const settings = NotificationSettings();
      expect(settings.prayer, isTrue);
      expect(settings.quran, isFalse);
      expect(settings.hadith, isFalse);
      expect(settings.astronomy, isFalse);
      expect(settings.observation, isFalse);
      expect(settings.isEnabled('astronomy'), isFalse);
      expect(settings.isEnabled('unknown'), isFalse);
    });

    test('وقت الراحة يعبر منتصف الليل', () {
      const settings = NotificationSettings(
        quietHoursEnabled: true,
        quietStartHour: 22,
        quietEndHour: 7,
      );
      expect(settings.coversHour(22), isTrue);
      expect(settings.coversHour(3), isTrue);
      expect(settings.coversHour(6), isTrue);
      expect(settings.coversHour(7), isFalse);
      expect(settings.isQuiet(DateTime(2026, 6, 1, 23)), isTrue);
    });

    test('الجسر يطبّق الإعدادات على التفضيلات المحلية القائمة', () async {
      final repository = IdentityRepository();
      await repository.reset();
      await repository.save(
        const NoorIdentity(
          notification: NotificationSettings(
            prayer: false,
            quran: true,
            astronomy: false,
            observation: true,
          ),
        ),
      );
      expect(await AppPrefs.notificationEnabled('fajr'), isFalse);
      expect(await AppPrefs.astroNotificationEnabled('meteor'), isFalse);
      // فرصة الرصد مستقلة عن إشعارات الفلك العامة.
      expect(await AppPrefs.astroNotificationEnabled('opportunity'), isTrue);
      await IdentityNotificationBridge().reset();
      expect(await AppPrefs.notificationEnabled('fajr'), isTrue);
      expect(await AppPrefs.astroNotificationEnabled('opportunity'), isFalse);
    });
  });

  group('تخزين الهوية', () {
    test(
      'القراءة تعكس إعدادات الصلاة والفلك الفعلية ولا تعيد كتابتها',
      () async {
        final repository = IdentityRepository();
        await repository.reset();
        for (final key in kActualPrayers) {
          await AppPrefs.setNotificationEnabled(key, false);
        }
        await AppPrefs.setAstroNotificationEnabled('opportunity', true);
        final loaded = await repository.load();
        expect(loaded.notification.prayer, isFalse);
        expect(loaded.notification.observation, isTrue);
        // مجرد عرض الهوية لا يغيّر إعدادات الشاشات الأخرى.
        for (final key in kActualPrayers) {
          expect(await AppPrefs.notificationEnabled(key), isFalse);
        }
        await repository.reset();
      },
    );

    test('الحفظ وإعادة الضبط محليان بالكامل', () async {
      final repository = IdentityRepository();
      await repository.reset();
      await repository.save(
        const NoorIdentity(
          knowledgeInterests: {KnowledgeInterest.fiqh},
          astronomyInterests: {AstronomyInterest.eclipses},
          favoriteSubjectIds: {'fiqh', 'eclipses'},
          learningLevel: LearningLevel.intermediate,
          observationRegion: ObservationRegion.egypt,
        ),
      );
      final loaded = await repository.load();
      expect(loaded.knowledgeInterests, {KnowledgeInterest.fiqh});
      expect(loaded.astronomyInterests, {AstronomyInterest.eclipses});
      expect(loaded.favoriteSubjectIds, {'fiqh', 'eclipses'});
      expect(loaded.learningLevel, LearningLevel.intermediate);
      expect(loaded.observationRegion, ObservationRegion.egypt);
      await repository.reset();
      final empty = await repository.load();
      expect(empty.isEmpty, isTrue);
    });
  });
}
