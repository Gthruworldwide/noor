import 'package:flutter_test/flutter_test.dart';

import 'package:noor/storage/services/recitation_storage_manager.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('RecitationStorageManager', () {
    test('calculateTotalSize is a valid function', () {
      expect(RecitationStorageManager.calculateTotalSize, isA<Function>());
    });

    test('initializeDefaultDirectory is a valid function', () {
      expect(
        RecitationStorageManager.initializeDefaultDirectory,
        isA<Function>(),
      );
    });

    test('initializeRetainDirectory is a valid function', () {
      expect(
        RecitationStorageManager.initializeRetainDirectory,
        isA<Function>(),
      );
    });

    test('deleteAll is a valid function', () {
      expect(RecitationStorageManager.deleteAll, isA<Function>());
    });
  });
}
