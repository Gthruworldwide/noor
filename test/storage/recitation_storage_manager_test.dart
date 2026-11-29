import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:noor/storage/services/recitation_storage_manager.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;
  late Directory reciter1;
  late Directory reciter2;

  Future<void> writeMp3(Directory dir, String name, int bytes) async {
    final f = File('${dir.path}/$name');
    await f.writeAsBytes(List<int>.filled(bytes, 0));
  }

  setUp(() async {
    root = await Directory.systemTemp.createTemp('noor_storage_test');
    reciter1 = Directory('${root.path}/reciter1')..createSync(recursive: true);
    reciter2 = Directory('${root.path}/reciter2')..createSync(recursive: true);

    await writeMp3(reciter1, '001.mp3', 100);
    await writeMp3(reciter1, '010.mp3', 200);
    await writeMp3(reciter1, '011.mp3', 300);
    await writeMp3(reciter1, 'note.noor', 999); // امتداد قديم لا يُحتسب
    await writeMp3(reciter2, '001.mp3', 1000); // قارئ آخر لا يُحتسب للأول
  });

  tearDown(() async {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  test('audioExt is .mp3 not legacy .noor', () {
    expect(RecitationStorageManager.audioExt, '.mp3');
    expect(RecitationStorageManager.surahFileName(1), '001.mp3');
    expect(RecitationStorageManager.surahFileName(10), '010.mp3');
  });

  test(
    'calculateReaderSize computes only the specified reciter folder',
    () async {
      final size = await RecitationStorageManager.calculateReaderSize(
        'reciter1',
        root,
      );
      // 100 + 200 + 300 = 600؛ `.noor` غير محتسب؛ reciter2 غير محتسب.
      expect(size, 600);

      final size2 = await RecitationStorageManager.calculateReaderSize(
        'reciter2',
        root,
      );
      expect(size2, 1000);
    },
  );

  test('calculateReaderSize accepts reciter folder itself', () async {
    final size = await RecitationStorageManager.calculateReaderSize(
      'reciter1',
      reciter1,
    );
    expect(size, 600);
  });

  test('calculateTotalSize sums all .mp3 across readers', () async {
    final total = await RecitationStorageManager.calculateTotalSize(root);
    expect(total, 1600); // .mp3 (100+200+300+1000)؛ `.noor` غير محتسب
  });

  test('deleteSurah removes surah 1 only, not 10 or 11', () async {
    final deleted = await RecitationStorageManager.deleteSurah(1, reciter1);
    expect(deleted, true);
    expect(File('${reciter1.path}/001.mp3').existsSync(), false);
    expect(File('${reciter1.path}/010.mp3').existsSync(), true);
    expect(File('${reciter1.path}/011.mp3').existsSync(), true);
    expect(File('${reciter1.path}/note.noor').existsSync(), true);
  });

  test('deleteSurah 10 does not delete 1 or 11', () async {
    await RecitationStorageManager.deleteSurah(10, reciter1);
    expect(File('${reciter1.path}/001.mp3').existsSync(), true);
    expect(File('${reciter1.path}/010.mp3').existsSync(), false);
    expect(File('${reciter1.path}/011.mp3').existsSync(), true);
  });

  test('sanitizeReciterKey matches DownloadService folder sanitizing', () {
    expect(RecitationStorageManager.sanitizeReciterKey('a b/c'), 'a_b_c');
    expect(RecitationStorageManager.sanitizeReciterKey(''), 'reciter');
  });
}
