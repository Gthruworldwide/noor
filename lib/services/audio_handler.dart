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

  Stream<Duration> get positionStream => _player.positionStream;
  Stream<Duration?> get durationStream => _player.durationStream;
  Stream<bool> get playingStream => _player.playingStream;
  Stream<int?> get currentIndexStream => _player.currentIndexStream;
  Stream<LoopMode> get loopModeStream => _player.loopModeStream;
  Stream<double> get speedStream => _player.speedStream;
  Stream<PlayerState> get playerStateStream => _player.playerStateStream;
  bool get isPlaying => _player.playing;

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

  MediaItem _item(AudioTrack t) =>
      MediaItem(id: t.id, title: t.title, artist: t.subtitle);

  /// يشغّل الملف المحمّل إن وُجد، وإلا يبث من الإنترنت.
  Future<void> playTracks(List<AudioTrack> tracks, {int index = 0}) async {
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
    await _player.setAudioSources(sources, initialIndex: startIndex);
    await _player.play();
  }

  @override
  Future<void> play() async {
    // بث مباشر أُوقف مؤقتًا: نُغلق الاتصال كليًا (0 بايت)، ثم نعيد الاتصال
    // فورًا عند الضغط على تشغيل بدل إبقاء المخزن مفتوحًا.
    if (_liveRadioPaused) {
      final tracks = _tracks;
      if (tracks.isNotEmpty) {
        var index = _liveRadioPausedIndex;
        if (index < 0 || index >= tracks.length) index = 0;
        await playTracks(tracks, index: index);
        return;
      }
    }
    await _player.play();
  }

  @override
  Future<void> pause() async {
    if (_liveRadioActive) {
      _liveRadioPausedIndex = _player.currentIndex ?? 0;
      _liveRadioPaused = true;
      // stop وليس pause: يغلق تدفق HTTP بالكامل فلا يُنزَّل أي بايت.
      await _player.stop();
      return;
    }
    await _player.pause();
  }

  @override
  Future<void> stop() async {
    _liveRadioActive = false;
    _liveRadioPaused = false;
    await _player.stop();
  }

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> skipToNext() => _player.seekToNext();

  @override
  Future<void> skipToPrevious() => _player.seekToPrevious();

  @override
  Future<void> fastForward() =>
      _player.seek(Duration(seconds: (_player.position.inSeconds + 10)));

  @override
  Future<void> rewind() => _player.seek(
    Duration(seconds: (_player.position.inSeconds - 10).clamp(0, 1 << 30)),
  );

  @override
  Future<void> setSpeed(double speed) => _player.setSpeed(speed);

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

  Future<void> dispose() => _player.dispose();
}

/// استخدم بديلًا صامتًا عند تعذّر تهيئة audio_service أثناء الإقلاع.
/// يمنع تعليق شاشة البداية ويُبقي بقية التطبيق قابلة للاستخدام.
class SilentAudioHandler extends NoorAudioHandler {
  SilentAudioHandler() : super(silent: true);

  @override
  Future<void> playTracks(List<AudioTrack> tracks, {int index = 0}) async {}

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
