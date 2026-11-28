import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/models.dart';
import 'package:noor/services/download_service.dart';

Moshaf _moshaf({
  String server = 'https://cdn.mp3quran.net/audio/test/r1/',
  List<int> surahs = const [1, 114],
}) => Moshaf(
  id: 7,
  name: 'حفص عن عاصم - مرتل',
  rewayaId: 1,
  server: server,
  surahTotal: surahs.length,
  surahList: surahs,
);

void main() {
  group('Moshaf audio URLs', () {
    test('uses the HTTPS server from the source with 3-digit surah names', () {
      final m = _moshaf();
      expect(m.isPlayable, isTrue);
      expect(m.surahUrl(1), 'https://cdn.mp3quran.net/audio/test/r1/001.mp3');
      expect(m.surahUrl(114), 'https://cdn.mp3quran.net/audio/test/r1/114.mp3');
    });

    test('never builds a URL for a surah outside surah_list', () {
      expect(() => _moshaf().surahUrl(2), throwsArgumentError);
    });

    test('rejects non-HTTPS or non-directory servers and empty lists', () {
      expect(
        () =>
            _moshaf(server: 'http://cdn.mp3quran.net/audio/test/r1/')
                .surahUrl(1),
        throwsArgumentError,
      );
      expect(
        () =>
            _moshaf(server: 'https://cdn.mp3quran.net/audio/test/r1')
                .surahUrl(1),
        throwsArgumentError,
      );
      expect(_moshaf(surahs: const []).isPlayable, isFalse);
    });
  });

  group('Downloaded audio verification', () {
    test('accepts ID3 and raw MPEG sync, rejects HTML error pages', () {
      expect(isMp3Bytes([0x49, 0x44, 0x33, 0x04, 0x00]), isTrue);
      expect(isMp3Bytes([0xFF, 0xFB, 0x90, 0x00]), isTrue);
      expect(isMp3Bytes('<html>404 Not Found</html>'.codeUnits), isFalse);
      expect(isMp3Bytes(const []), isFalse);
    });
  });
}
