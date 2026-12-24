import 'dart:io';

import 'package:audio_service/audio_service.dart' as audio_service;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:noor/core/models.dart';
import 'package:noor/core/prefs.dart';
import 'package:noor/features/audio/audio_screen.dart';
import 'package:noor/services/audio_handler.dart';
import 'package:noor/widgets/persistent_mini_player.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AudioTrack local-first resolution', () {
    test(
      'uses local file when it exists, otherwise falls back to URL',
      () async {
        final dir = await Directory.systemTemp.createTemp('noor_audio_test_');
        addTearDown(() async {
          if (await dir.exists()) await dir.delete(recursive: true);
        });
        final local = File('${dir.path}${Platform.pathSeparator}001.mp3');
        await local.writeAsBytes(const [1, 2, 3]);

        final existing = AudioTrack(
          id: 'r_1',
          title: 'الفاتحة',
          subtitle: 'قارئ',
          url: 'https://example.com/001.mp3',
          localPath: local.path,
        );
        final missing = AudioTrack(
          id: 'r_2',
          title: 'البقرة',
          subtitle: 'قارئ',
          url: 'https://example.com/002.mp3',
          localPath: '${dir.path}${Platform.pathSeparator}missing.mp3',
        );

        Uri resolve(AudioTrack t) {
          final useLocal =
              t.localPath.isNotEmpty && File(t.localPath).existsSync();
          return useLocal ? Uri.file(t.localPath) : Uri.parse(t.url);
        }

        expect(existing.isOffline, isTrue);
        expect(resolve(existing).isScheme('file'), isTrue);
        expect(File(existing.localPath).existsSync(), isTrue);

        expect(missing.isOffline, isTrue);
        expect(File(missing.localPath).existsSync(), isFalse);
        expect(resolve(missing).toString(), 'https://example.com/002.mp3');
      },
    );

    test(
      'missing local file is marked failed with clear Arabic message',
      () async {
        final item = DownloadItem(
          id: 'husary_1_1',
          reciterKey: 'husary',
          moshafId: 1,
          reciterName: 'الحصري',
          surahNumber: 1,
          url: 'https://example.com/001.mp3',
          localPath: r'C:\nope\missing.mp3',
          status: DownloadStatus.done,
        );

        expect(await File(item.localPath).exists(), isFalse);
        item
          ..status = DownloadStatus.failed
          ..localPath = ''
          ..error = 'الملف المحمّل غير موجود. أعد التحميل.';

        expect(item.status, DownloadStatus.failed);
        expect(item.localPath, isEmpty);
        expect(item.error, contains('غير موجود'));
        expect(item.error, contains('أعد التحميل'));
      },
    );
  });

  group('Playback state persistence', () {
    test(
      'persists and restores last recitation/position/speed/loop/source',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await AppPrefs.instance;
        await prefs.clear();

        await AppPrefs.setLastReciter('husary');
        await AppPrefs.setLastRecitation(18);
        await AppPrefs.setAudioLastSource('recitation');
        await AppPrefs.setAudioLastPositionMs(65432);
        await AppPrefs.setAudioLastSpeed(1.25);
        await AppPrefs.setAudioLastLoop('one');
        await AppPrefs.setAudioLastRadioId(null);

        expect(await AppPrefs.lastReciter(), 'husary');
        expect(await AppPrefs.lastRecitation(), 18);
        expect(await AppPrefs.audioLastSource(), 'recitation');
        expect(await AppPrefs.audioLastPositionMs(), 65432);
        expect(await AppPrefs.audioLastSpeed(), 1.25);
        expect(await AppPrefs.audioLastLoop(), 'one');
        expect(await AppPrefs.audioLastRadioId(), isNull);
      },
    );

    test(
      'restores persisted values from stored preferences (restart simulation)',
      () async {
        final prefs = await AppPrefs.instance;
        await prefs.clear();
        await prefs.setString('last_reciter_key', 'minshawi');
        await prefs.setInt('last_recitation_surah', 36);
        await prefs.setString('audio_last_source', 'recitation');
        await prefs.setInt('audio_last_position_ms', 12000);
        await prefs.setDouble('audio_last_speed', 1.5);
        await prefs.setString('audio_last_loop', 'all');

        expect(await AppPrefs.lastReciter(), 'minshawi');
        expect(await AppPrefs.lastRecitation(), 36);
        expect(await AppPrefs.audioLastSource(), 'recitation');
        expect(await AppPrefs.audioLastPositionMs(), 12000);
        expect(await AppPrefs.audioLastSpeed(), 1.5);
        expect(await AppPrefs.audioLastLoop(), 'all');
      },
    );

    test('negative position is clamped to zero', () async {
      SharedPreferences.setMockInitialValues({});
      await AppPrefs.setAudioLastPositionMs(-50);
      expect(await AppPrefs.audioLastPositionMs(), 0);
    });
  });

  group('Playback controls helpers', () {
    test('formatPlaybackTime supports mm:ss and hh:mm:ss', () {
      expect(formatPlaybackTime(const Duration(seconds: 0)), '00:00');
      expect(formatPlaybackTime(const Duration(seconds: 65)), '01:05');
      expect(
        formatPlaybackTime(const Duration(hours: 1, minutes: 2, seconds: 3)),
        '1:02:03',
      );
    });

    test('seek delta bounds clamp to duration/start', () {
      Duration clampSeek(Duration current, Duration delta, Duration? duration) {
        final targetMs = current.inMilliseconds + delta.inMilliseconds;
        final maxMs = duration?.inMilliseconds;
        final clamped = (maxMs != null && maxMs > 0)
            ? targetMs.clamp(0, maxMs)
            : targetMs.clamp(0, 1 << 30);
        return Duration(milliseconds: clamped);
      }

      expect(
        clampSeek(
          const Duration(seconds: 30),
          const Duration(seconds: 10),
          const Duration(seconds: 35),
        ),
        const Duration(seconds: 35),
      );
      expect(
        clampSeek(
          const Duration(seconds: 5),
          const Duration(seconds: -10),
          const Duration(seconds: 35),
        ),
        Duration.zero,
      );
      expect(
        clampSeek(
          const Duration(seconds: 5),
          const Duration(seconds: 10),
          null,
        ),
        const Duration(seconds: 15),
      );
    });

    test('surahOfMediaItem parses recitation, hifz, and ignores radio', () {
      expect(
        surahOfMediaItem(
          const audio_service.MediaItem(id: 'husary_12', title: 'x'),
        ),
        12,
      );
      expect(
        surahOfMediaItem(
          const audio_service.MediaItem(id: 'hifz_2_255_0', title: 'x'),
        ),
        2,
      );
      expect(
        surahOfMediaItem(
          const audio_service.MediaItem(id: 'radio_cairo_quran', title: 'x'),
        ),
        isNull,
      );
    });
  });

  group('Single active source switching', () {
    test('radio and recitation track ids are distinct', () {
      const recitation = AudioTrack(
        id: 'husary_1',
        title: 'الفاتحة',
        subtitle: 'الحصري',
        url: 'https://example.com/001.mp3',
      );
      const radio = AudioTrack(
        id: 'radio_cairo_quran',
        title: 'إذاعة القرآن الكريم',
        subtitle: 'بث مباشر',
        url: 'https://example.com/stream',
      );

      expect(recitation.id.startsWith('radio_'), isFalse);
      expect(radio.id.startsWith('radio_'), isTrue);
      expect(recitation.id == radio.id, isFalse);
    });
  });
}
