import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:noor/core/locale/locale_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});

  group('LocaleController', () {
    test('direction is RTL for Arabic', () {
      expect(
        LocaleController.directionOf(const Locale('ar')),
        equals(TextDirection.rtl),
      );
    });

    test('direction is LTR for English', () {
      expect(
        LocaleController.directionOf(const Locale('en')),
        equals(TextDirection.ltr),
      );
    });

    test('isRtl returns true only for Arabic', () {
      expect(LocaleController.isRtl(const Locale('ar')), isTrue);
      expect(LocaleController.isRtl(const Locale('en')), isFalse);
    });

    test('default locale code is ar', () async {
      // LocaleController.locale() falls back to 'ar' when no preference is stored.
      final locale = await LocaleController.locale();
      expect(locale.languageCode, equals('ar'));
    });
  });

  group('ARB translation keys', () {
    test('Arabic and English ARB files have the same keys', () {
      final arFile = File('lib/l10n/app_ar.arb');
      final enFile = File('lib/l10n/app_en.arb');
      expect(arFile.existsSync(), isTrue);
      expect(enFile.existsSync(), isTrue);

      final arJson =
          jsonDecode(arFile.readAsStringSync()) as Map<String, dynamic>;
      final enJson =
          jsonDecode(enFile.readAsStringSync()) as Map<String, dynamic>;

      // Remove metadata keys (@@locale, etc.) before comparing.
      final arKeys = arJson.keys.where((k) => !k.startsWith('@')).toSet();
      final enKeys = enJson.keys.where((k) => !k.startsWith('@')).toSet();

      expect(arKeys, equals(enKeys));
      expect(arKeys, isNotEmpty);
    });

    test('basic translation keys are present', () {
      final arFile = File('lib/l10n/app_ar.arb');
      final arJson =
          jsonDecode(arFile.readAsStringSync()) as Map<String, dynamic>;
      for (final key in [
        'appName',
        'settings',
        'language',
        'quran',
        'hadith',
        'retry',
      ]) {
        expect(arJson.containsKey(key), isTrue, reason: 'missing key: $key');
      }
    });
  });
}
