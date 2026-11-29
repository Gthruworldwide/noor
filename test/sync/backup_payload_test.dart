import 'package:flutter_test/flutter_test.dart';

import 'package:noor/sync/models/user_backup_payload.dart';

void main() {
  group('UserBackupPayload', () {
    test('default values', () {
      final payload = UserBackupPayload();
      expect(payload.isDarkMode, false);
      expect(payload.selectedFontSize, 'medium');
      expect(payload.selectedCity, '');
      expect(payload.selectedCalculationMethod, 'egyptian');
      expect(payload.reminderTimes, []);
      expect(payload.remindersEnabled, true);
      expect(payload.lastSurahNumber, 1);
      expect(payload.lastAyahNumber, 1);
      expect(payload.lastReadAt, '');
      expect(payload.favoriteSurahNumbers, []);
      expect(payload.downloadedSurahs, {});
    });

    test('fromMap and toMap roundtrip', () {
      final original = UserBackupPayload(
        isDarkMode: true,
        selectedFontSize: 'large',
        selectedCity: 'Cairo',
        selectedCalculationMethod: 'makari',
        reminderTimes: ['05:00', '13:00'],
        remindersEnabled: false,
        lastSurahNumber: 50,
        lastAyahNumber: 300,
      );
      final map = original.toMap();
      final recovered = UserBackupPayload.fromMap(map);
      expect(recovered.isDarkMode, true);
      expect(recovered.selectedFontSize, 'large');
      expect(recovered.selectedCity, 'Cairo');
      expect(recovered.selectedCalculationMethod, 'makari');
      expect(recovered.reminderTimes, ['05:00', '13:00']);
      expect(recovered.remindersEnabled, false);
      expect(recovered.lastSurahNumber, 50);
      expect(recovered.lastAyahNumber, 300);
    });

    test('copyWith updates fields', () {
      final original = UserBackupPayload(
        isDarkMode: true,
        selectedFontSize: 'large',
        selectedCity: 'Cairo',
        selectedCalculationMethod: 'makari',
      );
      final copied = original.copyWith(isDarkMode: false);
      expect(copied.isDarkMode, false);
      expect(copied.selectedFontSize, 'large');
    });
  });
}
