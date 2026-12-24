import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';

class AudioTrack {
  final String id;
  final String title;
  final String subtitle;
  final String url;
  final String localPath;

  const AudioTrack({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.url,
    this.localPath = '',
  });

  bool get isOffline => localPath.isNotEmpty;
}

/// مشغل يعمل في الخلفية وعلى شاشة القفل عبر audio_service + just_audio.
/// يضمن تشغيل الملفات المحلية حتى إذا تعذّرت جلسة الصوت الخلفية، ويستقبل PlayerException
/// ويرفعه عبر صوتيات التطبيق وليس فشلاً صامتاً.
class NoorAudioHandler extends BaseAudioHandler with QueueHandler, SeekHandler {
  NoorAudioHandler({bool silent = false}) {
    if (!silent) {
      // just_audio يقرأ نفس المثيل عند setActive؛ نضبطه قبل أي تشغيل.
      _sessionReady = _configureAudioSession();
      _bind();
    }
  }

  final AudioPlayer _player = AudioPlayer(
    // بث مباشر مقتصد: مخزن صغير حتى لا يستهلك البث بيانات لا تُسمع.
    audioLoadConfiguration: const AudioLoadConfiguration(
      androidLoadControl: AndroidLoadControl(
        minBufferDuration: Duration(seconds: 5),
        maxBufferDuration: Duration(seconds: 12),
        bufferForPlaybackDuration: Duration(seconds: 2),
      ),
    ),
  );
  Future<void>? _sessionReady;
  List<AudioTrack> _tracks = const [];
  bool _liveRadioActive = false;
  bool _liveRadioPaused = false;
  int _liveRadioPausedIndex = 0;
  Future<void> _op = Future<void>.value();
  final StreamController<String> _errorController =
      StreamController<String>.broadcast();

  Stream<Duration> get positionStream => _player.positionStream;
  Stream<Duration?> get durationStream => _player.durationStream;
  Stream<bool> get playingStream => _player.playingStream;
  Stream<int?> get currentIndexStream => _player.currentIndexStream;
  Stream<LoopMode> get loopModeStream => _player.loopModeStream;
  Stream<double> get speedStream => _player.speedStream;
  Stream<PlayerState> get playerStateStream => _player.playerStateStream;
  Stream<String> get errorStream => _errorController.stream;
  bool get isPlaying => _player.playing;
  List<AudioTrack> get tracks => List<AudioTrack>.unmodifiable(_tracks);
  int? get currentIndex => _player.currentIndex;

  /// يُسلسل العمليات لتجنب تداخل النقرات السريعة/تبديل التبويبات.
  Future<T> _enqueue<T>(Future<T> Function() action) {
    final future = _op.catchError((_) {}).then((_) => action());
    _op = future.then<void>((_) {}, onError: (_, _) {});
    return future;
  }

  /// صحيح بعد إيقاف بث مباشر مؤقتًا مع إغلاق الاتصال؛ play() يعيد فتحه.
  bool get isLiveRadioPaused => _liveRadioPaused;

  /// جلسة صوت مضبوطة صراحةً للتشغيل في الخلفية وبوضوح تام:
  /// - iOS: `playback` (تشغيل في الخلفية دون ميكروفون) + `spokenAudio`
  ///   + Bluetooth A2DP وAirPlay.
  /// - Android: `speech` + `usage=media` + أولوية تركيز كاملة `gain`
  ///   + إيقاف مؤقت بدل خفض الصوت المشوّش عند مكالمة/إشعار.
  /// لا يغيّر الجلسة المصدر؛ ولا تضخّم أو معالجة تخفّض الجودة.
  Future<void> _configureAudioSession() async {
    try {
      final session = await AudioSession.instance;
      await session.configure(
        AudioSessionConfiguration(
          avAudioSessionCategory: AVAudioSessionCategory.playback,
          avAudioSessionMode: AVAudioSessionMode.defaultMode,
          avAudioSessionCategoryOptions:
              AVAudioSessionCategoryOptions.allowBluetoothA2dp |
              AVAudioSessionCategoryOptions.allowAirPlay,
          androidAudioAttributes: const AndroidAudioAttributes(
            contentType: AndroidAudioContentType.music,
            usage: AndroidAudioUsage.media,
          ),
          androidAudioFocusGainType: AndroidAudioFocusGainType.gain,
          androidWillPauseWhenDucked: true,
        ),
      );
    } catch (_) {
      // منصة غير مدعومة أو إعداد مرفوض: just_audio يستمر بإعداداته الافتراضية.
    }
  }

  void _bind() {
    _player.playbackEventStream.listen(
      (_) {},
      onError: (Object e, StackTrace _) {
        _errorController.add(_friendlyError(e));
      },
    );

    _player.playingStream.listen((playing) {
      playbackState.add(
        playbackState.value.copyWith(
          controls: [
            MediaControl.skipToPrevious,
            MediaControl.rewind,
            if (playing) MediaControl.pause else MediaControl.play,
            MediaControl.fastForward,
            MediaControl.skipToNext,
          ],
          playing: playing,
          processingState: AudioProcessingState.ready,
        ),
      );
    });

    _player.positionStream.listen((pos) {
      playbackState.add(
        playbackState.value.copyWith(
          updatePosition: pos,
          bufferedPosition: _player.bufferedPosition,
          speed: _player.speed,
        ),
      );
    });

    _player.currentIndexStream.listen((index) {
      if (index != null && index < _tracks.length) {
        mediaItem.add(_item(_tracks[index]));
      }
    });
  }

  String _friendlyError(Object error) {
    if (error is PlayerException) {
      final msg = (error.message ?? '').toLowerCase();
      if (msg.contains('source error') || msg.contains('404')) {
        return 'تعذّر تشغيل الملف الصوتي. قد يكون الملف تالفًا أو الرابط غير متاح.';
      }
      return 'تعذّر تشغيل الصوت حاليًا. تحقق من الاتصال أو أعد المحاولة.';
    }
    final msg = error.toString().toLowerCase();
    if (msg.contains('socket') ||
        msg.contains('network') ||
        msg.contains('connection') ||
        msg.contains('host')) {
      return 'انقطع الاتصال بالإنترنت أثناء التشغيل. تحقق من الشبكة ثم أعد المحاولة.';
    }
    return 'حدث خطأ أثناء تشغيل الصوت. أعد المحاولة.';
  }

  MediaItem _item(AudioTrack t) =>
      MediaItem(id: t.id, title: t.title, artist: t.subtitle);

  /// يشغّل الملف المحمّل إن وُجد، وإلا يبث من الإنترنت.
  Future<void> playTracks(
    List<AudioTrack> tracks, {
    int index = 0,
    bool autoPlay = true,
    Duration? initialPosition,
  }) async {
    return _enqueue(() async {
      await _sessionReady;
      _tracks = tracks;
      _liveRadioPaused = false;
      final startIndex = index < 0 ? 0 : (index < tracks.length ? index : 0);
      _liveRadioActive =
          tracks.isNotEmpty && tracks[startIndex].id.startsWith('radio_');
      final sources = tracks.map((t) {
        final local = t.localPath;
        final useLocal = local.isNotEmpty && File(local).existsSync();
        final uri = useLocal ? Uri.file(local) : Uri.parse(t.url);
        return AudioSource.uri(uri, tag: _item(t));
      }).toList();
      try {
        await _player.setAudioSources(
          sources,
          initialIndex: startIndex,
          initialPosition: initialPosition ?? Duration.zero,
        );
      } on PlayerException catch (e) {
        // إذا فشل المصدر المحلي (ملف تالف/ناقص) جرّب البث للمقطع المطلوب فقط.
        if (tracks.isNotEmpty) {
          final t = tracks[startIndex];
          final local = t.localPath;
          final hasLocal = local.isNotEmpty && File(local).existsSync();
          if (hasLocal && t.url.isNotEmpty) {
            _errorController.add(
              'تعذّر تشغيل الملف المحمّل، سيتم تشغيل البث من الإنترنت.',
            );
            await _player.setAudioSources(
              [AudioSource.uri(Uri.parse(t.url), tag: _item(t))],
              initialIndex: 0,
              initialPosition: initialPosition ?? Duration.zero,
            );
            if (autoPlay) await _player.play();
            return;
          }
        }
        _errorController.add(_friendlyError(e));
        rethrow;
      } catch (e) {
        _errorController.add(_friendlyError(e));
        rethrow;
      }
      if (autoPlay) {
        await _player.play();
      }
    });
  }

  @override
  Future<void> play() async {
    return _enqueue(() async {
      // بث مباشر أُوقف مؤقتًا: نُغلق الاتصال كليًا (0 بايت)، ثم نعيد الاتصال
      // فورًا عند الضغط على تشغيل بدل إبقاء المخزن مفتوحًا.
      if (_liveRadioPaused) {
        final tracks = _tracks;
        if (tracks.isNotEmpty) {
          var index = _liveRadioPausedIndex;
          if (index < 0 || index >= tracks.length) index = 0;
          _liveRadioPaused = false;
          final t = tracks[index];
          final uri = Uri.parse(t.url);
          await _player.setAudioSources([
            AudioSource.uri(uri, tag: _item(t)),
          ], initialIndex: 0);
          await _player.play();
          return;
        }
      }
      if (_player.audioSource == null) return;
      await _player.play();
    });
  }

  @override
  Future<void> pause() async {
    return _enqueue(() async {
      if (_liveRadioActive) {
        _liveRadioPausedIndex = _player.currentIndex ?? 0;
        _liveRadioPaused = true;
        // stop وليس pause: يغلق تدفق HTTP بالكامل فلا يُنزَّل أي بايت.
        await _player.stop();
        return;
      }
      await _player.pause();
    });
  }

  @override
  Future<void> stop() async {
    return _enqueue(() async {
      _liveRadioActive = false;
      _liveRadioPaused = false;
      await _player.stop();
    });
  }

  @override
  Future<void> seek(Duration position) => _enqueue(() async {
    final duration = _player.duration;
    final maxMs = duration?.inMilliseconds;
    final targetMs = maxMs != null && maxMs > 0
        ? position.inMilliseconds.clamp(0, maxMs)
        : position.inMilliseconds.clamp(0, 1 << 30);
    await _player.seek(Duration(milliseconds: targetMs));
  });

  @override
  Future<void> skipToNext() => _enqueue(() => _player.seekToNext());

  @override
  Future<void> skipToPrevious() => _enqueue(() => _player.seekToPrevious());

  @override
  Future<void> fastForward() => _enqueue(() async {
    final duration = _player.duration;
    final target = _player.position + const Duration(seconds: 10);
    final max = duration;
    await _player.seek(max != null && target > max ? max : target);
  });

  @override
  Future<void> rewind() => _enqueue(() async {
    final target = _player.position - const Duration(seconds: 10);
    await _player.seek(target < Duration.zero ? Duration.zero : target);
  });

  @override
  Future<void> setSpeed(double speed) =>
      _enqueue(() => _player.setSpeed(speed));

  /// مستوى الصوت الحالي (0.0 - 1.0).
  double get volume => _player.volume;

  Future<void> setVolume(double volume) =>
      _player.setVolume(volume.clamp(0.0, 1.0));

  /// تبديل تشغيل/إيقاف مؤقت بما يتوافق مع حالة البث المباشر.
  Future<void> togglePlayPause() async {
    if (_player.playing) {
      await pause();
    } else {
      await play();
    }
  }

  @override
  Future<void> setRepeatMode(AudioServiceRepeatMode repeatMode) async {
    switch (repeatMode) {
      case AudioServiceRepeatMode.one:
        await _player.setLoopMode(LoopMode.one);
      case AudioServiceRepeatMode.all:
        await _player.setLoopMode(LoopMode.all);
      case AudioServiceRepeatMode.none:
        await _player.setLoopMode(LoopMode.off);
      case AudioServiceRepeatMode.group:
        await _player.setLoopMode(LoopMode.all);
    }
  }

  Future<void> setLoopMode(LoopMode mode) => _player.setLoopMode(mode);

  Future<void> dispose() async {
    await _errorController.close();
    await _player.dispose();
  }
}

/// استخدم بديلًا صامتًا عند تعذّر تهيئة audio_service أثناء الإقلاع.
/// يمنع تعليق شاشة البداية ويُبقي بقية التطبيق قابلة للاستخدام.
class SilentAudioHandler extends NoorAudioHandler {
  SilentAudioHandler() : super(silent: true);

  @override
  Future<void> playTracks(
    List<AudioTrack> tracks, {
    int index = 0,
    bool autoPlay = true,
    Duration? initialPosition,
  }) async {}

  @override
  Future<void> play() async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> seek(Duration position) async {}

  @override
  Future<void> skipToNext() async {}

  @override
  Future<void> skipToPrevious() async {}

  @override
  Future<void> fastForward() async {}

  @override
  Future<void> rewind() async {}

  @override
  Future<void> setSpeed(double speed) async {}

  @override
  Future<void> setVolume(double volume) async {}

  @override
  Future<void> togglePlayPause() async {}

  @override
  Future<void> setLoopMode(LoopMode mode) async {}

  @override
  Future<void> setRepeatMode(AudioServiceRepeatMode repeatMode) async {}
}

Future<NoorAudioHandler> initAudioHandler({NoorAudioHandler? handler}) =>
    AudioService.init(
      builder: () => handler ?? NoorAudioHandler(),
      config: AudioServiceConfig(
        androidNotificationChannelId: 'com.noorapp.noor.audio',
        androidNotificationChannelName: 'تلاوة نور',
        androidNotificationOngoing: true,
        androidStopForegroundOnPause: false,
      ),
    );
