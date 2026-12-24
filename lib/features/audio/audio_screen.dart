import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart' as audio_service;
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/di.dart';
import '../../core/failures.dart';
import '../../core/l10n.dart';
import '../../core/models.dart';
import '../../core/navigation/noor_link_bus.dart';
import '../../core/prefs.dart';

import 'package:just_audio/just_audio.dart';

import '../../core/surah_names.dart';
import '../../core/theme/noor_theme.dart';
import '../../services/audio_handler.dart';
import '../../services/radio_catalog_service.dart';
import '../../services/reciter_catalog_service.dart';
import '../../services/remote_config_service.dart';
import '../../services/user_sync_service.dart';
import '../../widgets/audio_artwork_card.dart';
import '../../widgets/common.dart';
import 'download_controls.dart';
import 'labeled_dropdown.dart';
import '../../widgets/persistent_mini_player.dart';

const Map<String, String> _everyAyahFolderByReciter = {
  'husary': 'Husary_128kbps',
  'munshawi': 'Minshawy_Murattal_128kbps',
  'abdulbasit': 'Abdul_Basit_Murattal_192kbps',
  'mustafaismail': 'Mustafa_Ismail_48kbps',
  'banna': 'Mahmoud_Ali_Al_Banna_32kbps',
};

String? everyAyahUrl(String reciterKey, int surah, int ayah) {
  final folder = _everyAyahFolderByReciter[reciterKey];
  if (folder == null) return null;
  final s = surah.toString().padLeft(3, '0');
  final a = ayah.toString().padLeft(3, '0');
  return 'https://everyayah.com/data/$folder/$s$a.mp3';
}

const String kUnknownSizeHint = 'الحجم يتحدد أثناء التحميل';

/// نصّ الوقت في المشغّل المصغّر، بدون أي مصطلحات تقنية.
String formatPlaybackTime(Duration d) {
  final hours = d.inHours;
  final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return hours > 0 ? '$hours:$minutes:$seconds' : '$minutes:$seconds';
}

String formatDownloadSize(int bytes) {
  if (bytes >= 1024 * 1024 * 1024) {
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} جيجابايت';
  }
  return '${(bytes / (1024 * 1024)).round()} ميجابايت';
}

class AudioScreen extends StatefulWidget {
  const AudioScreen({
    super.key,
    this.recitersLoader,
    this.radioLoader,
    this.downloadsLoader,
  });

  /// حقن اختياري للاختبارات فقط؛ القيم الافتراضية تستخدم الخدمات الحقيقية.
  final Future<List<ReciterCatalogEntry>> Function()? recitersLoader;
  final Future<List<RadioStation>> Function()? radioLoader;
  final Future<List<DownloadItem>> Function()? downloadsLoader;

  @override
  State<AudioScreen> createState() => _AudioScreenState();
}

class _AudioScreenState extends State<AudioScreen> {
  bool _loading = true;
  AppFailure? _error;
  List<ReciterCatalogEntry> _reciters = [];
  String? _selectedKey;
  List<DownloadItem> _downloads = [];
  StreamSubscription<DownloadItem>? _sub;
  StreamSubscription<void>? _detailsSub;
  StreamSubscription<audio_service.MediaItem?>? _mediaSub;
  StreamSubscription<String>? _errorSub;
  audio_service.MediaItem? _mediaItem;
  double _progress = 0;
  double _speed = 1;
  LoopMode _loop = LoopMode.off;
  bool _playing = false;
  final Set<int> _downloadingSurah = <int>{};
  Duration _position = Duration.zero;
  Duration? _duration;
  Timer? _positionSaveTimer;
  bool _restoringState = false;
  Future<void> _playOp = Future<void>.value();
  // Hifz repeat state
  bool _hifzActive = false;
  int _hifzSurah = 1;
  int _hifzFrom = 1;
  int _hifzTo = 1;
  int _hifzRepeat = 3; // 0 = infinite
  int _hifzCurrentAyah = 0;
  List<Ayah> _hifzAyahs = const [];
  // التبويب الفرعي النشط: player | recitations | radio
  String _subTab = 'recitations';
  List<RadioStation> _radioStations = const [];
  String? _selectedRadioId;
  bool _isLiveRadio = false;
  bool _buffering = false;
  // وضع توفير البيانات ومؤقت النوم وعدّاد استهلاك البث المباشر.
  bool _dataSaver = true;
  int _sleepMinutes = 0;
  Timer? _sleepTimer;
  Duration _radioListened = Duration.zero;
  DateTime? _radioSegmentStart;
  int _activeRadioKbps = 0;
  // صحيح إذا تغيّرت جودة البث أثناء الإيقاف المؤقت؛ يلزم إعادة اتصال عند التشغيل.
  bool _radioReconnect = false;
  // ربط التنقل المركزي: تشغيل سورة قادمة من تبويب آخر.
  late final NoorLinkBus _bus;
  PlaySurahAudioIntent? _pendingPlay;
  // مستوى الصوت قبل الكتم، وقيمة الشريط الحالية (متزامنة مع Ctrl+M).
  double _previousVolume = 1.0;
  double _volume = 1.0;
  // موضع مؤقت أثناء سحب شريط التقدم.
  int? _dragPositionMs;
  int _lastRecitationSurah = 1;
  // هل التخطيط الحالي ضيّق (هاتف/نافذة أقل من 900dp)؟
  bool _narrowLayout = true;

  /// الزمن الفعلي للاستماع للبث (يتوقف عند الإيقاف المؤقت).
  Duration get _radioElapsed {
    final start = _radioSegmentStart;
    if (start == null) return _radioListened;
    return _radioListened + DateTime.now().difference(start);
  }

  RadioStation? get _selectedRadio {
    final id = _selectedRadioId;
    if (id == null) return null;
    for (final station in _radioStations) {
      if (station.id == id) return station;
    }
    return null;
  }

  void _onRemoteConfig() {
    if (!mounted) return;
    unawaited(_refreshRecitersFromConfig());
  }

  Future<void> _refreshRecitersFromConfig() async {
    try {
      final catalog = await reciterCatalogService.load();
      final disabled = RemoteConfigService.instance.disabledReciters.toSet();
      final reciters = catalog.reciters
          .where((r) => !disabled.contains(r.id))
          .toList();
      if (!mounted || reciters.isEmpty) return;
      final selected = _selectedKey;
      final nextSelected =
          (selected != null && reciters.any((r) => r.id == selected))
          ? selected
          : reciters.first.id;
      setState(() {
        _reciters = reciters;
        _selectedKey = nextSelected;
      });
    } catch (_) {}
  }

  @override
  void initState() {
    super.initState();
    _bus = NoorLinkBus.instance;
    _bus.addListener(_onLink);
    WidgetsBinding.instance.addPostFrameCallback((_) => _onLink());
    RemoteConfigService.instance.revision.addListener(_onRemoteConfig);
    _sub = downloadService.changes.stream.listen((_) => _refreshDownloads());
    _detailsSub = downloadService.detailsRequested.stream.listen((_) {
      _openDownloads();
    });
    _mediaSub = audioHandler.mediaItem.listen((item) {
      if (!mounted) return;
      setState(() {
        _mediaItem = item;
        final id = item?.id ?? '';
        _isLiveRadio = id.startsWith('radio_');
        if (!_isLiveRadio) _buffering = false;
        if (id.startsWith('hifz_')) {
          final parts = id.split('_'); // hifz_{surah}_{ayah}_{repeatIdx}
          if (parts.length >= 4) {
            _hifzActive = true;
            _hifzCurrentAyah = int.tryParse(parts[2]) ?? _hifzCurrentAyah;
          }
        } else if (id.isNotEmpty) {
          _hifzActive = false;
          _hifzCurrentAyah = 0;
        }
      });
      unawaited(_persistPlaybackState());
    });
    _errorSub = audioHandler.errorStream.listen((message) {
      if (!mounted) return;
      setState(() => _buffering = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
    });
    audioHandler.playingStream.listen((v) {
      if (!mounted) return;
      final elapsed = _radioElapsed;
      final wasPlaying = _playing;
      setState(() {
        if (_isLiveRadio) {
          if (v) {
            _radioSegmentStart ??= DateTime.now();
          } else {
            // الإيقاف المؤقت يغلق التدفق؛ نجمّد العدّاد عند اللحظة الحالية.
            _radioListened = elapsed;
            _radioSegmentStart = null;
          }
        }
        _playing = v;
        // في التخطيط الضيّق ننتقل تلقائيًا إلى «المشغّل الآن» عند بدء التشغيل.
        if (v && !wasPlaying && _narrowLayout && _subTab != 'player') {
          _subTab = 'player';
        }
      });
      unawaited(_persistPlaybackState());
    });
    audioHandler.positionStream.listen((v) {
      if (mounted) setState(() => _position = v);
    });
    audioHandler.durationStream.listen((v) {
      if (mounted) setState(() => _duration = v);
    });
    audioHandler.loopModeStream.listen((v) {
      if (mounted) setState(() => _loop = v);
      unawaited(AppPrefs.setAudioLastLoop(_loopName(v)));
    });
    audioHandler.speedStream.listen((v) {
      if (mounted) setState(() => _speed = v);
      unawaited(AppPrefs.setAudioLastSpeed(v));
    });
    _positionSaveTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      unawaited(_persistPlaybackState());
    });
    unawaited(
      AppPrefs.radioDataSaver().then((v) {
        if (mounted) setState(() => _dataSaver = v);
      }, onError: (_) {}),
    );
    _volume = audioHandler.volume.clamp(0.0, 1.0).toDouble();
    unawaited(
      _load().then((_) {
        if (mounted && downloadService.consumeDetailsRequest()) {
          _openDownloads();
        }
      }),
    );
  }

  /// زر «التفاصيل» في الإشعار النهائي يفتح شاشة التحميلات.
  Future<void> _openDownloads() async {
    if (!mounted) return;
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const DownloadsPage()));
  }

  @override
  void dispose() {
    unawaited(_persistPlaybackState());
    _bus.removeListener(_onLink);
    RemoteConfigService.instance.revision.removeListener(_onRemoteConfig);
    _sub?.cancel();
    _detailsSub?.cancel();
    _mediaSub?.cancel();
    _errorSub?.cancel();
    _sleepTimer?.cancel();
    _positionSaveTimer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      List<ReciterCatalogEntry> reciters;
      final injectedReciters = widget.recitersLoader;
      if (injectedReciters != null) {
        reciters = await injectedReciters();
      } else {
        final catalog = await reciterCatalogService.load();
        final disabled = RemoteConfigService.instance.disabledReciters.toSet();
        reciters = catalog.reciters
            .where((r) => !disabled.contains(r.id))
            .toList();
      }
      if (reciters.isEmpty) throw const ServerFailure();

      String? savedKey;
      try {
        savedKey = await AppPrefs.lastReciter();
      } catch (_) {}
      final validKeys = reciters.map((r) => r.id).toSet();
      final chosenKey = (savedKey != null && validKeys.contains(savedKey))
          ? savedKey
          : reciters.first.id;

      List<RadioStation> stations;
      final injectedRadio = widget.radioLoader;
      if (injectedRadio != null) {
        stations = await injectedRadio();
      } else {
        try {
          stations = (await radioCatalogService.load()).stations;
        } catch (_) {
          stations = const [];
        }
      }

      int lastSurah = 1;
      try {
        lastSurah = await AppPrefs.lastRecitation() ?? 1;
      } catch (_) {}

      if (!mounted) return;
      setState(() {
        _reciters = reciters;
        _selectedKey = chosenKey;
        _radioStations = stations;
        _selectedRadioId ??= stations.isNotEmpty ? stations.first.id : null;
        _lastRecitationSurah = lastSurah.clamp(1, 114);
        _loading = false;
      });
      await _refreshDownloads();
      final hadPending = _pendingPlay != null;
      _handlePendingIntent();
      if (!hadPending) {
        await _restorePlaybackState();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e is AppFailure ? e : const ServerFailure();
      });
    }
  }

  Future<void> _refreshDownloads() async {
    List<DownloadItem> items;
    final injected = widget.downloadsLoader;
    if (injected != null) {
      try {
        items = await injected();
      } catch (_) {
        items = const [];
      }
    } else {
      try {
        items = await downloadService.database.downloads();
      } catch (_) {
        items = const [];
      }
    }
    final verified = <DownloadItem>[];
    for (final item in items) {
      if (item.status == DownloadStatus.done &&
          item.localPath.isNotEmpty &&
          !await File(item.localPath).exists()) {
        final missing = item
          ..status = DownloadStatus.failed
          ..localPath = ''
          ..error = 'الملف المحمّل غير موجود. أعد التحميل.';
        if (injected == null) {
          try {
            await downloadService.database.saveDownload(missing);
          } catch (_) {}
        }
        verified.add(missing);
      } else {
        verified.add(item);
      }
    }
    if (!mounted) return;
    setState(() => _downloads = verified);
  }

  ReciterCatalogEntry? get _selected {
    final key = _selectedKey;
    if (key == null) return _reciters.isEmpty ? null : _reciters.first;
    for (final r in _reciters) {
      if (r.id == key) return r;
    }
    return _reciters.isEmpty ? null : _reciters.first;
  }

  int _moshafId(String reciterId) => reciterId.hashCode & 0x7fffffff;
  List<int> get _surahNumbers => List<int>.generate(114, (i) => i + 1);

  Future<void> _selectReciter(String? key) async {
    if (key == null) return;
    setState(() => _selectedKey = key);
    await AppPrefs.setLastReciter(key);
    await _refreshDownloads();
  }

  DownloadItem? _downloadFor(int surah) {
    final r = _selected;
    if (r == null) return null;
    final mid = _moshafId(r.id);
    return _downloads
        .where(
          (d) =>
              d.surahNumber == surah &&
              (d.moshafId == mid || d.reciterKey == r.id),
        )
        .firstOrNull;
  }

  bool _isDownloaded(int surah) {
    final r = _selected;
    if (r == null) return false;
    final mid = _moshafId(r.id);
    return _downloads.any(
      (d) =>
          d.surahNumber == surah &&
          (d.moshafId == mid || d.reciterKey == r.id) &&
          d.status == DownloadStatus.done &&
          d.localPath.isNotEmpty &&
          File(d.localPath).existsSync(),
    );
  }

  List<AudioTrack> _tracks() {
    final r = _selected;
    if (r == null) return const [];
    final mid = _moshafId(r.id);
    return _surahNumbers.map((n) {
      final downloaded = _downloads
          .where(
            (d) =>
                d.surahNumber == n &&
                (d.moshafId == mid || d.reciterKey == r.id) &&
                d.status == DownloadStatus.done &&
                d.localPath.isNotEmpty &&
                File(d.localPath).existsSync(),
          )
          .firstOrNull;
      return AudioTrack(
        id: '${r.id}_$n',
        title: surahNameAr(n),
        subtitle: r.nameAr,
        url: r.surahUrl(n),
        localPath: downloaded?.localPath ?? '',
      );
    }).toList();
  }

  String _loopName(LoopMode mode) {
    switch (mode) {
      case LoopMode.one:
        return 'one';
      case LoopMode.all:
        return 'all';
      case LoopMode.off:
        return 'off';
    }
  }

  LoopMode _loopFromName(String value) {
    switch (value) {
      case 'one':
        return LoopMode.one;
      case 'all':
        return LoopMode.all;
      default:
        return LoopMode.off;
    }
  }

  Future<void> _persistPlaybackState() async {
    if (_restoringState) return;
    try {
      final item = audioHandler.mediaItem.valueOrNull ?? _mediaItem;
      final isRadio = _isLiveRadio || (item?.id.startsWith('radio_') ?? false);
      await AppPrefs.setAudioLastSource(isRadio ? 'radio' : 'recitation');
      await AppPrefs.setLastRecitation(_lastRecitationSurah);
      final reciterId = _selected?.id;
      if (reciterId != null && reciterId.isNotEmpty) {
        await AppPrefs.setLastReciter(reciterId);
      }
      if (isRadio) {
        await AppPrefs.setAudioLastRadioId(_selectedRadioId);
        await AppPrefs.setAudioLastPositionMs(0);
      } else {
        await AppPrefs.setAudioLastRadioId(null);
        await AppPrefs.setAudioLastPositionMs(_position.inMilliseconds);
      }
      await AppPrefs.setAudioLastSpeed(_speed);
      await AppPrefs.setAudioLastLoop(_loopName(_loop));
    } catch (_) {
      // لا نُفشل التشغيل بسبب فشل حفظ الحالة.
    }
  }

  Future<void> _restorePlaybackState() async {
    _restoringState = true;
    try {
      final current = _mediaItem;
      if (audioHandler.isPlaying || (current?.id.isNotEmpty ?? false)) {
        return;
      }
      final source = await AppPrefs.audioLastSource();
      final speed = await AppPrefs.audioLastSpeed();
      final loop = _loopFromName(await AppPrefs.audioLastLoop());
      final positionMs = await AppPrefs.audioLastPositionMs();
      final lastRadioId = await AppPrefs.audioLastRadioId();
      final lastSurah =
          (await AppPrefs.lastRecitation() ?? _lastRecitationSurah).clamp(
            1,
            114,
          );

      if (!mounted) return;
      setState(() {
        _speed = speed.clamp(0.5, 2.0).toDouble();
        _loop = loop;
        _lastRecitationSurah = lastSurah;
      });
      try {
        await audioHandler.setSpeed(_speed);
      } catch (_) {}
      try {
        await audioHandler.setLoopMode(_loop);
      } catch (_) {}

      // لا نستعيد البث المباشر تلقائيًا لتجنب استهلاك البيانات/بدء الصوت المفاجئ.
      if (source == 'radio') {
        if (lastRadioId != null &&
            _radioStations.any((s) => s.id == lastRadioId)) {
          if (mounted) setState(() => _selectedRadioId = lastRadioId);
        }
        return;
      }

      // استعادة آخر تلاوة بدون تشغيل تلقائي.
      final r = _selected;
      if (r == null) return;
      final tracks = _tracks();
      final index = tracks.indexWhere((t) => t.id == '${r.id}_$lastSurah');
      final safeIndex = index < 0 ? 0 : index;
      if (tracks.isEmpty) return;
      await audioHandler.playTracks(
        tracks,
        index: safeIndex,
        autoPlay: false,
        initialPosition: Duration(
          milliseconds: positionMs < 0 ? 0 : positionMs,
        ),
      );
      if (!mounted) return;
      setState(() {
        _position = Duration(milliseconds: positionMs < 0 ? 0 : positionMs);
        _isLiveRadio = false;
      });
    } catch (_) {
      // الاستعادة اختيارية؛ لا تمنع استخدام الشاشة.
    } finally {
      _restoringState = false;
    }
  }

  Future<void> _runPlayOp(Future<void> Function() action) {
    _playOp = _playOp.catchError((_) {}).then((_) => action());
    return _playOp;
  }

  Future<void> _playSurah(int surah) async {
    final r = _selected;
    if (r == null) return;
    await _runPlayOp(() async {
      _cancelSleepTimer();
      final previousSurah = _lastRecitationSurah;
      try {
        await AppPrefs.setLastRecitation(surah);
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _isLiveRadio = false;
        _radioListened = Duration.zero;
        _radioSegmentStart = null;
        _activeRadioKbps = 0;
        _lastRecitationSurah = surah;
        if (_narrowLayout) _subTab = 'player';
      });

      final downloads = List<DownloadItem>.from(_downloads);
      DownloadItem? downloaded;
      final mid = _moshafId(r.id);
      for (final d in downloads) {
        if (d.surahNumber == surah &&
            (d.moshafId == mid || d.reciterKey == r.id) &&
            d.status == DownloadStatus.done &&
            d.localPath.isNotEmpty) {
          downloaded = d;
          break;
        }
      }
      if (downloaded != null && !await File(downloaded.localPath).exists()) {
        final missing = downloaded
          ..status = DownloadStatus.failed
          ..localPath = ''
          ..error = 'الملف المحمّل غير موجود. أعد التحميل.';
        try {
          await downloadService.database.saveDownload(missing);
        } catch (_) {}
        if (mounted) {
          setState(() {
            final idx = _downloads.indexWhere((d) => d.id == missing.id);
            if (idx >= 0) _downloads[idx] = missing;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'الملف المحمّل غير موجود على الجهاز. سيتم تشغيل السورة من الإنترنت.',
              ),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }

      final tracks = _tracks();
      final index = tracks.indexWhere((t) => t.id == '${r.id}_$surah');
      try {
        await audioHandler.playTracks(tracks, index: index < 0 ? 0 : index);
        await _persistPlaybackState();
      } catch (_) {
        if (!mounted) return;
        setState(() => _lastRecitationSurah = previousSurah);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'تعذّر تشغيل السورة. تحقق من الاتصال بالإنترنت أو أعد تحميل الملف.',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    });
  }

  void _onLink() {
    final openAudio = _bus.consume<OpenAudioIntent>();
    if (openAudio != null) {
      final reciterId = openAudio.reciterId;
      if (reciterId != null) _selectReciterById(reciterId);
      if (mounted) setState(() => _subTab = 'player');
      return;
    }
    _handlePendingIntent();
  }

  /// ينفّذ نية التشغيل القادمة؛ إن لم تُحمَّل قائمة القراء بعد تُحفظ للتنفيذ
  /// بعد اكتمال التحميل.
  void _handlePendingIntent() {
    final queued = _pendingPlay;
    if (queued != null) {
      if (_reciters.isEmpty) return;
      _pendingPlay = null;
      if (queued.reciterId != null) {
        _selectReciterById(queued.reciterId!);
      }
      unawaited(_playSurah(queued.surahId));
      return;
    }
    final intent = _bus.consume<PlaySurahAudioIntent>();
    if (intent == null) return;
    if (_reciters.isEmpty) {
      _pendingPlay = intent;
      return;
    }
    if (intent.reciterId != null) {
      _selectReciterById(intent.reciterId!);
    }
    unawaited(_playSurah(intent.surahId));
  }

  /// يختار القارئ المطلوب إن كان في القائمة المحمّلة ويحفظ اختياره.
  void _selectReciterById(String id) {
    if (!_reciters.any((r) => r.id == id)) return;
    setState(() => _selectedKey = id);
    unawaited(AppPrefs.setLastReciter(id));
  }

  Future<void> _playRadio(RadioStation station) async {
    try {
      final results = await Connectivity().checkConnectivity();
      final hasNetwork = results.any((r) => r != ConnectivityResult.none);
      if (!hasNetwork) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'لا يوجد اتصال بالإنترنت. الإذاعة المباشرة تحتاج اتصالاً بالشبكة.',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _isLiveRadio = true;
      _selectedRadioId = station.id;
      _hifzActive = false;
      _buffering = true;
      _radioListened = Duration.zero;
      _radioSegmentStart = null;
      _radioReconnect = false;
      if (_narrowLayout) _subTab = 'player';
    });

    final primary = station.urlFor(dataSaver: _dataSaver);
    final urls = <String>[
      primary,
      // لو فشل البث المنخفض نعود للجودة الكاملة بدل تعطيل الإذاعة.
      if (primary != station.url) station.url,
      if (station.id == 'cairo_quran')
        'https://stream.radiojar.com/8s5u5tpdtwzuv',
    ].where((u) => u.trim().isNotEmpty).toSet().toList(growable: false);

    Object? lastError;
    for (final url in urls) {
      try {
        await audioHandler.playTracks([
          AudioTrack(
            id: 'radio_${station.id}',
            title: station.nameAr,
            subtitle: 'بث مباشر',
            url: url,
          ),
        ], index: 0);
        if (mounted) {
          setState(() {
            _buffering = false;
            _activeRadioKbps = url == primary
                ? station.bitrateFor(dataSaver: _dataSaver)
                : station.bitrateKbps;
          });
        }
        return;
      } catch (e) {
        lastError = e;
      }
    }

    if (!mounted) return;
    setState(() => _buffering = false);
    final msg = lastError == null
        ? 'تعذّر الاتصال بالبث المباشر. تحقق من الإنترنت ثم أعد المحاولة.'
        : 'تعذّر تشغيل البث المباشر حالياً. تحقق من الإنترنت ثم أعد المحاولة.';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _toggleRadioPlayback(RadioStation station) async {
    final sameStation = _isLiveRadio && _selectedRadioId == station.id;
    final hasLoaded = _mediaItem?.id == 'radio_${station.id}';
    if (sameStation && _playing) {
      await audioHandler.pause();
      return;
    }
    if (sameStation &&
        hasLoaded &&
        audioHandler.isLiveRadioPaused &&
        !_radioReconnect) {
      // استئناف فوري: المشغّل يحتفظ بالإذاعة ويعيد فتح الاتصال عند play().
      await audioHandler.play();
      return;
    }
    await _playRadio(station);
  }

  Future<void> _setDataSaver(bool value) async {
    if (_dataSaver == value) return;
    setState(() => _dataSaver = value);
    await AppPrefs.setRadioDataSaver(value);
    final station = _selectedRadio;
    if (!mounted) return;
    if (_isLiveRadio && station != null) {
      if (_playing) {
        // إعادة الاتصال بالجودة المختارة أثناء التشغيل.
        await _playRadio(station);
      } else {
        // البث مغلق الآن؛ أعِد الاتصال بالجودة الجديدة عند التشغيل التالي.
        _radioReconnect = true;
      }
    }
  }

  void _cancelSleepTimer() {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    if (_sleepMinutes != 0) setState(() => _sleepMinutes = 0);
  }

  void _setSleepTimer(int minutes) {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    setState(() => _sleepMinutes = minutes);
    if (minutes <= 0) return;
    _sleepTimer = Timer(Duration(minutes: minutes), () async {
      _sleepTimer = null;
      // pause يغلق تدفق البث المباشر بالكامل (0 بايت بعد ذلك).
      await audioHandler.pause();
      if (!mounted) return;
      setState(() {
        _sleepMinutes = 0;
        _radioListened = _radioElapsed;
        _radioSegmentStart = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('أُوقف البث المباشر تلقائيًا بعد انتهاء المؤقت.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    });
  }

  Future<void> _downloadOneSurah(int n) async {
    final r = _selected;
    if (r == null || _isDownloaded(n)) return;
    if (!mounted) return;
    setState(() => _downloadingSurah.add(n));
    await downloadService.downloadSurah(
      reciterKey: r.id,
      reciterName: r.nameAr,
      moshafId: _moshafId(r.id),
      surah: n,
      url: r.surahUrl(n),
    );
    await _refreshDownloads();
    if (!mounted) return;
    setState(() => _downloadingSurah.remove(n));
    final item = _downloadFor(n);
    if (item != null &&
        item.status == DownloadStatus.failed &&
        item.error?.isNotEmpty == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(item.error!),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _downloadAll() async {
    final r = _selected;
    if (r == null) return;
    setState(() => _progress = 0.01);
    final surahs = _surahNumbers;
    final files = surahs.map((n) => (url: r.surahUrl(n), surah: n)).toList();
    final bytes = await downloadService.estimateTotalBytes(files);
    if (!mounted) return;
    final l10n = NoorL10n.of(context);
    final isIOS = !kIsWeb && Platform.isIOS;
    final isAndroid = !kIsWeb && Platform.isAndroid;
    final lines = <String>[
      bytes == null
          ? kUnknownSizeHint
          : l10n.downloadEstimatedSize(formatDownloadSize(bytes)),
      l10n.downloadSequential(surahs.length),
      ...l10n.platformDownloadHints(
        isIOS: isIOS,
        isAndroid: isAndroid,
        isWeb: kIsWeb,
      ),
    ];
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.downloadMushafTitle),
        content: Text(lines.join('\n\n')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.downloadCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.downloadStart),
          ),
        ],
      ),
    );
    setState(() => _progress = 0);
    if (ok != true) return;
    await downloadService.enqueueMushaf(
      reciterKey: r.id,
      reciterName: r.nameAr,
      moshafId: _moshafId(r.id),
      surahNumbers: surahs,
      urlFor: r.surahUrl,
    );
    await _refreshDownloads();
  }

  bool _isDesktop() {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.macOS ||
        defaultTargetPlatform == TargetPlatform.linux;
  }

  bool _isTypingInTextField() {
    final focusContext = FocusManager.instance.primaryFocus?.context;
    if (focusContext == null) return false;
    if (focusContext.widget is EditableText) return true;
    return focusContext.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  Future<void> _seekBy(Duration delta) async {
    if (_isTypingInTextField() || _isLiveRadio) return;
    final duration = _duration ?? Duration.zero;
    final targetMs = _position.inMilliseconds + delta.inMilliseconds;
    final maxMs = duration.inMilliseconds;
    final clamped = maxMs > 0
        ? targetMs.clamp(0, maxMs)
        : targetMs.clamp(0, 1 << 30);
    await audioHandler.seek(Duration(milliseconds: clamped));
  }

  Future<void> _seekToStart() async {
    if (_isTypingInTextField() || _isLiveRadio) return;
    await audioHandler.seek(Duration.zero);
  }

  Future<void> _cycleReciter(int delta) async {
    if (_isTypingInTextField() || _reciters.isEmpty) return;
    final current = _selected?.id;
    final idx = _reciters.indexWhere((r) => r.id == current);
    final base = idx < 0 ? 0 : idx;
    final next = (base + delta) % _reciters.length;
    final normalized = next < 0 ? next + _reciters.length : next;
    await _selectReciter(_reciters[normalized].id);
  }

  Future<void> _openReciterPicker() async {
    if (_isTypingInTextField() || _reciters.isEmpty) return;
    final chosen = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        return SafeArea(
          child: ListView.builder(
            itemCount: _reciters.length,
            itemBuilder: (context, index) {
              final reciter = _reciters[index];
              final selected = reciter.id == _selectedKey;
              return ListTile(
                selected: selected,
                leading: Icon(
                  selected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                ),
                title: Text(reciter.nameAr),
                subtitle: reciter.styleAr.isEmpty
                    ? null
                    : Text(reciter.styleAr),
                onTap: () => Navigator.of(ctx).pop(reciter.id),
              );
            },
          ),
        );
      },
    );
    if (chosen != null) {
      await _selectReciter(chosen);
    }
  }

  /// يبدّل كتم الصوت عبر اختصار Ctrl+M؛ يحفظ مستوى الصوت قبل الكتم لإعادة تشغيله.
  Future<void> _toggleMuteFromKeyboard() async {
    if (_isTypingInTextField()) return;
    await _toggleMute();
  }

  Future<void> _toggleMute() async {
    if (_volume > 0) {
      _previousVolume = _volume;
      await audioHandler.setVolume(0);
      if (mounted) setState(() => _volume = 0);
    } else {
      final restored = _previousVolume > 0 ? _previousVolume : 1.0;
      await audioHandler.setVolume(restored);
      if (mounted) setState(() => _volume = restored);
    }
  }

  Future<void> _cycleLoop() async {
    final next = _loop == LoopMode.off
        ? LoopMode.all
        : _loop == LoopMode.all
        ? LoopMode.one
        : LoopMode.off;
    await audioHandler.setLoopMode(next);
  }

  Future<void> _cycleSpeed() async {
    final next = _speed >= 2 ? 0.75 : _speed + 0.25;
    await audioHandler.setSpeed(next);
  }

  Future<void> _togglePlayPause() async {
    if (_isLiveRadio) {
      final station = _selectedRadio;
      if (station != null) {
        await _toggleRadioPlayback(station);
        return;
      }
    }
    if (_mediaItem == null) {
      await _playSurah(_lastRecitationSurah);
      return;
    }
    if (_playing) {
      await audioHandler.pause();
    } else {
      await audioHandler.play();
    }
  }

  Future<void> _pickSleepTimer() async {
    final chosen = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Text(
                'مؤقت النوم',
                style: Theme.of(ctx).textTheme.titleMedium,
              ),
            ),
            for (final m in const [0, 15, 30, 60])
              ListTile(
                minTileHeight: 56,
                leading: Icon(
                  m == _sleepMinutes
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                ),
                title: Text(m == 0 ? 'إيقاف المؤقت' : '$m دقيقة'),
                selected: m == _sleepMinutes,
                onTap: () => Navigator.of(ctx).pop(m),
              ),
          ],
        ),
      ),
    );
    if (chosen != null) _setSleepTimer(chosen);
  }

  ReciterCatalogEntry? _reciterForItem(audio_service.MediaItem? item) {
    final id = item?.id;
    if (id == null || id.startsWith('radio_') || id.startsWith('hifz_')) {
      return null;
    }
    final idx = id.lastIndexOf('_');
    if (idx <= 0) return null;
    final reciterId = id.substring(0, idx);
    for (final r in _reciters) {
      if (r.id == reciterId) return r;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const LoadingView('جارٍ تحميل قائمة القرّاء');
    if (_error != null) return ErrorView(failure: _error!, onRetry: _load);

    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= 900;
    _narrowLayout = !isWide;
    final announcement = RemoteConfigService.instance.announcementAr;

    final content = Column(
      children: [
        if (announcement.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Card(
              color: Theme.of(context).colorScheme.tertiaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Icon(
                      Icons.campaign_outlined,
                      color: Theme.of(context).colorScheme.onTertiaryContainer,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        announcement,
                        style: TextStyle(
                          color: Theme.of(context)
                              .colorScheme
                              .onTertiaryContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: _AudioSubTabBar(
            selected: _subTab,
            onSelected: (tab) {
              setState(() {
                _subTab = tab;
                _dragPositionMs = null;
              });
            },
          ),
        ),
        Expanded(child: isWide ? _buildDesktopBody() : _buildMobileBody()),
      ],
    );

    if (!_isDesktop()) return content;
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
            _seekBy(const Duration(seconds: 10)),
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
            _seekBy(const Duration(seconds: -10)),
        const SingleActivator(LogicalKeyboardKey.home): _seekToStart,
        const SingleActivator(
          LogicalKeyboardKey.arrowDown,
          control: true,
        ): () =>
            _cycleReciter(1),
        const SingleActivator(LogicalKeyboardKey.arrowUp, control: true): () =>
            _cycleReciter(-1),
        const SingleActivator(LogicalKeyboardKey.keyR, control: true):
            _openReciterPicker,
        const SingleActivator(LogicalKeyboardKey.keyM, control: true):
            _toggleMuteFromKeyboard,
      },
      child: Focus(autofocus: false, child: content),
    );
  }

  /// تخطيط الشاشات العريضة (>= 900dp): عمود ثابت للمشغّل وعمود للقائمة.
  Widget _buildDesktopBody() {
    final secondary = _subTab == 'radio'
        ? _buildRadioView()
        : _subTab == 'recitations'
        ? _buildRecitationsColumn()
        : null;
    if (secondary == null) {
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: _buildPlayerPanel(showVolume: true),
          ),
        ),
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 400,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: _buildPlayerPanel(showVolume: true),
          ),
        ),
        VerticalDivider(
          width: 1,
          thickness: 1,
          color: Theme.of(context).colorScheme.outlineVariant,
        ),
        Expanded(child: secondary),
      ],
    );
  }

  /// تخطيط الهاتف/النوافذ الضيّقة (< 900dp): تبويب فرعي واحد مع انتقال ناعم.
  Widget _buildMobileBody() {
    final Widget child;
    if (_subTab == 'player') {
      child = SingleChildScrollView(
        key: const ValueKey('audio-pane-player'),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: _buildPlayerPanel(showVolume: false),
          ),
        ),
      );
    } else if (_subTab == 'radio') {
      child = KeyedSubtree(
        key: const ValueKey('audio-pane-radio'),
        child: _buildRadioView(),
      );
    } else {
      child = KeyedSubtree(
        key: const ValueKey('audio-pane-recitations'),
        child: _buildRecitationsColumn(),
      );
    }
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 260),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.04),
            end: Offset.zero,
          ).animate(animation),
          child: child,
        ),
      ),
      child: child,
    );
  }

  Widget _buildRecitationsColumn() {
    final r = _selected;
    final done = _downloads
        .where((d) => d.status == DownloadStatus.done)
        .length;
    final activeSurah = _isLiveRadio ? null : surahOfMediaItem(_mediaItem);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: LabeledDropdown<String>(
            label: 'القارئ',
            value: _selectedKey ?? r?.id,
            options: _reciters
                .map((e) => LabeledOption(e.id, '${e.nameAr} — ${e.styleAr}'))
                .toList(),
            onChanged: _selectReciter,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DownloadAllButton(onPressed: _downloadAll),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: DownloadsButton(
                      count: done,
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const DownloadsPage(),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _openHifzSheet,
                      icon: const Icon(Icons.repeat_on_outlined),
                      label: const Text(
                        'وضع الحفظ',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: r == null
              ? const EmptyView('لم يتم العثور على قارئ متاح حالياً.')
              : CustomScrollView(
                  slivers: [
                    if (_progress > 0 && _progress < 1)
                      SliverToBoxAdapter(
                        child: LinearProgressIndicator(value: _progress),
                      ),
                    if (_hifzActive) SliverToBoxAdapter(child: _hifzPanel()),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
                      sliver: SliverList.builder(
                        itemCount: 114,
                        itemBuilder: (context, i) {
                          final n = i + 1;
                          final downloaded = _isDownloaded(n);
                          final item = _downloadFor(n);
                          final active = _downloadingSurah.contains(n);
                          final failed =
                              !downloaded &&
                              !active &&
                              item?.status == DownloadStatus.failed;
                          Widget? leading;
                          Widget trailing;
                          if (downloaded) {
                            leading = Icon(
                              Icons.check_circle,
                              color: Theme.of(context).colorScheme.primary,
                            );
                            trailing = const Icon(Icons.check_circle);
                          } else if (active ||
                              item?.status == DownloadStatus.downloading) {
                            leading = const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            );
                            trailing = const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            );
                          } else if (failed) {
                            leading = Icon(
                              Icons.warning_amber_rounded,
                              color: Theme.of(context).colorScheme.error,
                            );
                            trailing = ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 104),
                              child: SizedBox(
                                height: 48,
                                child: TextButton.icon(
                                  onPressed: () => _downloadOneSurah(n),
                                  icon: const Icon(Icons.refresh, size: 18),
                                  label: Text(
                                    NoorL10n.of(context).surahRetry,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                            );
                          } else {
                            leading = const Icon(Icons.cloud_outlined);
                            trailing = IconButton(
                              tooltip: 'تنزيل ${surahNameAr(n)}',
                              icon: const Icon(Icons.download_outlined),
                              onPressed: () => _downloadOneSurah(n),
                            );
                          }
                          final isCurrent = activeSurah == n;
                          return Card(
                            color: isCurrent
                                ? Theme.of(context)
                                      .colorScheme
                                      .secondaryContainer
                                      .withValues(alpha: 0.55)
                                : null,
                            child: ListTile(
                              minTileHeight: 60,
                              leading: leading,
                              title: Text(
                                surahNameAr(n),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              onTap: () => _playSurah(n),
                              trailing: trailing,
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }

  Future<void> _openHifzSheet() async {
    final r = _selected;
    if (r == null) return;
    if (r.verseBaseUrl.trim().isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('هذا القارئ لا يدعم وضع الحفظ بالآيات')),
      );
      return;
    }
    int surah = 1;
    int fromAyah = 1;
    int toAyah = 7;
    int repeat = 3;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: StatefulBuilder(
          builder: (ctx, setSheet) {
            final maxAyah = surahAyahCount(surah);
            fromAyah = fromAyah.clamp(1, maxAyah);
            toAyah = toAyah.clamp(1, maxAyah);
            if (toAyah < fromAyah) toAyah = fromAyah;
            List<DropdownMenuItem<int>> ayahItems(int max) => List.generate(
              max,
              (i) =>
                  DropdownMenuItem(value: i + 1, child: Text('آية ${i + 1}')),
            );
            return Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                0,
                16,
                16 + MediaQuery.of(ctx).viewInsets.bottom,
              ),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'وضع التحفيظ والتكرار',
                      style: Theme.of(ctx).textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'اختر السورة والنطاق وكرر التلاوة للمراجعة والحفظ.',
                      style: Theme.of(ctx).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<int>(
                      key: ValueKey('surah-$surah'),
                      initialValue: surah,
                      decoration: const InputDecoration(
                        labelText: 'السورة',
                        border: OutlineInputBorder(),
                      ),
                      items: List.generate(114, (i) {
                        final n = i + 1;
                        return DropdownMenuItem(
                          value: n,
                          child: Text('$n. ${surahNameAr(n)}'),
                        );
                      }),
                      onChanged: (v) {
                        if (v == null) return;
                        setSheet(() {
                          surah = v;
                          final m = surahAyahCount(surah);
                          fromAyah = 1;
                          toAyah = m < 7 ? m : 7;
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<int>(
                            key: ValueKey('from-$surah-$fromAyah-$maxAyah'),
                            initialValue: fromAyah,
                            decoration: const InputDecoration(
                              labelText: 'من آية',
                              border: OutlineInputBorder(),
                            ),
                            items: ayahItems(maxAyah),
                            onChanged: (v) => setSheet(() {
                              fromAyah = v ?? 1;
                              if (toAyah < fromAyah) toAyah = fromAyah;
                            }),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: DropdownButtonFormField<int>(
                            key: ValueKey('to-$surah-$toAyah-$maxAyah'),
                            initialValue: toAyah,
                            decoration: const InputDecoration(
                              labelText: 'إلى آية',
                              border: OutlineInputBorder(),
                            ),
                            items: ayahItems(maxAyah),
                            onChanged: (v) =>
                                setSheet(() => toAyah = v ?? fromAyah),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<int>(
                      key: ValueKey('repeat-$repeat'),
                      initialValue: repeat,
                      decoration: const InputDecoration(
                        labelText: 'عدد التكرار',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(value: 1, child: Text('مرة واحدة')),
                        DropdownMenuItem(value: 3, child: Text('3 مرات')),
                        DropdownMenuItem(value: 5, child: Text('5 مرات')),
                        DropdownMenuItem(value: 10, child: Text('10 مرات')),
                        DropdownMenuItem(value: 0, child: Text('∞ بدون توقف')),
                      ],
                      onChanged: (v) => setSheet(() => repeat = v ?? 3),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: () async {
                        Navigator.pop(ctx);
                        await _playHifzRange(
                          reciter: r,
                          surah: surah,
                          fromAyah: fromAyah,
                          toAyah: toAyah,
                          repeat: repeat,
                        );
                      },
                      icon: const Icon(Icons.play_arrow),
                      label: const Text('بدء التحفيظ'),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _playHifzRange({
    required ReciterCatalogEntry reciter,
    required int surah,
    required int fromAyah,
    required int toAyah,
    required int repeat,
  }) async {
    final start = fromAyah <= toAyah ? fromAyah : toAyah;
    final end = fromAyah <= toAyah ? toAyah : fromAyah;
    final infinite = repeat == 0;
    final passes = infinite ? 1 : repeat;
    final tracks = <AudioTrack>[];
    for (var rp = 0; rp < passes; rp++) {
      for (var a = start; a <= end; a++) {
        final url = reciter.verseUrl(surah, a);
        if (url.isEmpty) continue;
        tracks.add(
          AudioTrack(
            id: 'hifz_${surah}_${a}_$rp',
            title: '${surahNameAr(surah)} — الآية $a',
            subtitle: infinite
                ? '${reciter.nameAr} • تكرار مستمر'
                : '${reciter.nameAr} • التكرار ${rp + 1}/$repeat',
            url: url,
          ),
        );
      }
    }
    if (tracks.isEmpty) return;
    List<Ayah> ayahs = const [];
    try {
      ayahs = await quranService.ayahsFromBundle(surah, normalized: false);
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _hifzActive = true;
      _hifzSurah = surah;
      _hifzFrom = start;
      _hifzTo = end;
      _hifzRepeat = repeat;
      _hifzCurrentAyah = start;
      _hifzAyahs = ayahs;
    });
    final hifzTs = DateTime.now().millisecondsSinceEpoch;
    final ranges = await AppPrefs.hifzRanges();
    final key = '$surah:$start:$end';
    final nextRanges = [
      for (final r in ranges)
        if ('${r['surah']}:${r['from']}:${r['to']}' != key) r,
      {'surah': surah, 'from': start, 'to': end, 'updatedAt': hifzTs},
    ];
    await AppPrefs.setHifzRanges(nextRanges);
    unawaited(UserSyncService.instance.syncHifzRanges(nextRanges));
    await audioHandler.playTracks(tracks, index: 0);
    await audioHandler.setLoopMode(infinite ? LoopMode.all : LoopMode.off);
    if (!mounted) return;
    final repLabel = infinite ? '?' : '$repeat';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'بدأ وضع الحفظ: ${surahNameAr(surah)} الآيات $start-$end (التكرار: $repLabel)',
        ),
      ),
    );
  }

  Widget _hifzPanel() {
    final surahName = surahNameAr(_hifzSurah);
    final current = _hifzCurrentAyah > 0 ? _hifzCurrentAyah : _hifzFrom;
    final rep = _hifzRepeat == 0 ? '?' : '$_hifzRepeat';
    String ayahText = '';
    try {
      ayahText = _hifzAyahs.firstWhere((a) => a.numberInSurah == current).text;
    } catch (_) {}
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Card(
        color: Theme.of(context).colorScheme.secondaryContainer
            .withValues(alpha: 0.45),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'وضع التحفيظ والتكرار',
                      style: Theme.of(context).textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ),
                  IconButton(
                    tooltip: 'إيقاف وضع الحفظ',
                    onPressed: () async {
                      await audioHandler.stop();
                      await audioHandler.setLoopMode(LoopMode.off);
                      if (!mounted) return;
                      setState(() {
                        _hifzActive = false;
                        _hifzCurrentAyah = 0;
                      });
                    },
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              Text(
                '$surahName • من الآية $_hifzFrom إلى $_hifzTo • التكرار: $rep',
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface
                      .withValues(alpha: 0.8),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: Theme.of(context).colorScheme.primary
                        .withValues(alpha: 0.35),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'الآية الحالية: $current',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: Theme.of(context).colorScheme.primary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      ayahText.isNotEmpty ? ayahText : 'جارٍ تحميل نص الآية...',
                      style: NoorText.quran(context, size: 20),
                      textAlign: TextAlign.right,
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRadioView() {
    if (_radioStations.isEmpty) {
      return const EmptyView('لا توجد إذاعات متاحة حالياً.');
    }
    final featured = _radioStations.where((s) => s.featured).toList();
    final others = _radioStations.where((s) => !s.featured).toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
      children: [
        Card(
          child: SwitchListTile(
            value: _dataSaver,
            onChanged: _setDataSaver,
            secondary: const Icon(Icons.data_saver_on),
            title: const Text('توفير البيانات'),
            subtitle: const Text(
              'يستخدم بثًا منخفض الجودة عند توفره، ويوقف استهلاك البيانات تمامًا عند الإيقاف المؤقت.',
            ),
          ),
        ),
        const SizedBox(height: 4),
        for (final station in featured) _radioFeaturedCard(station),
        if (featured.isNotEmpty && others.isNotEmpty)
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 12, 4, 8),
            child: Text(
              'إذاعات أخرى',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        for (final station in (featured.isEmpty ? _radioStations : others))
          _radioTile(station),
      ],
    );
  }

  Widget _radioFeaturedCard(RadioStation station) {
    final selected = _selectedRadioId == station.id;
    final playingThis = _isLiveRadio && selected && _playing;
    return Card(
      color: Theme.of(context).colorScheme.primaryContainer
          .withValues(alpha: 0.45),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.radio, color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'إذاعة القرآن الكريم',
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                if (playingThis)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.errorContainer,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      'بث مباشر',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: Theme.of(context).colorScheme.onErrorContainer,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(station.nameAr, style: Theme.of(context).textTheme.titleSmall),
            if (station.descriptionAr.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  station.descriptionAr,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => _toggleRadioPlayback(station),
              icon: Icon(playingThis ? Icons.pause_circle : Icons.play_circle),
              label: Text(playingThis ? 'إيقاف مؤقت' : 'استمع الآن'),
            ),
            if (selected && _isLiveRadio && _activeRadioKbps > 0) ...[
              const SizedBox(height: 8),
              _RadioDataCounter(
                bitrateKbps: _activeRadioKbps,
                base: _radioListened,
                segmentStart: _radioSegmentStart,
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(
                  Icons.bedtime_outlined,
                  size: 18,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 6),
                Text(
                  'مؤقت النوم',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final minutes in const [0, 15, 30, 60])
                  ChoiceChip(
                    label: Text(minutes == 0 ? 'إيقاف' : '$minutes د'),
                    selected: _sleepMinutes == minutes,
                    onSelected: (_) => _setSleepTimer(minutes),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _radioTile(RadioStation station) {
    final selected = _selectedRadioId == station.id;
    final playingThis = _isLiveRadio && selected && _playing;
    return Card(
      child: ListTile(
        minTileHeight: 64,
        leading: Icon(
          playingThis ? Icons.radio : Icons.radio_outlined,
          color: selected ? Theme.of(context).colorScheme.primary : null,
        ),
        title: Text(
          station.nameAr,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          station.descriptionAr.isNotEmpty ? station.descriptionAr : 'بث مباشر',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: playingThis
            ? Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'بث مباشر',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: Theme.of(context).colorScheme.onErrorContainer,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              )
            : const Icon(Icons.play_arrow),
        onTap: () => _toggleRadioPlayback(station),
      ),
    );
  }

  Widget _buildPlayerPanel({required bool showVolume}) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final item = _mediaItem;
    final itemId = item?.id ?? '';
    final isRadioNow = _isLiveRadio || itemId.startsWith('radio_');
    final station = _selectedRadio;
    final surah = isRadioNow
        ? null
        : (surahOfMediaItem(item) ?? _lastRecitationSurah);
    final reciter = isRadioNow ? null : (_reciterForItem(item) ?? _selected);
    final title = isRadioNow
        ? (station?.nameAr ?? item?.title ?? 'الإذاعة المباشرة')
        : ((item?.title.isNotEmpty ?? false)
              ? item!.title
              : surahNameAr(surah ?? _lastRecitationSurah));
    final reciterName = isRadioNow
        ? (station?.descriptionAr.isNotEmpty == true
              ? station!.descriptionAr
              : 'بث مباشر')
        : (item?.artist?.isNotEmpty == true
              ? item!.artist!
              : (reciter?.nameAr ?? 'اختر قارئًا'));
    final isLocalNow =
        !isRadioNow &&
        item != null &&
        audioHandler.currentIndex != null &&
        audioHandler.currentIndex! < audioHandler.tracks.length &&
        audioHandler.tracks[audioHandler.currentIndex!].isOffline;
    final sourceLabel = isRadioNow
        ? 'بث مباشر'
        : (isLocalNow ? 'ملف محلي' : 'إنترنت');
    final imageUrl = isRadioNow ? station?.imageUrl : reciter?.imageUrl;
    final hasItem = item != null;
    final duration = _duration;
    final maxMs = duration?.inMilliseconds ?? 0;
    final currentMs = _dragPositionMs ?? _position.inMilliseconds;
    final sliderValue = maxMs > 0 ? currentMs.clamp(0, maxMs).toInt() : 0;
    final elapsed = Duration(milliseconds: sliderValue);
    final remaining = maxMs > 0 ? duration! - elapsed : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: AudioArtworkCard(
              key: const Key('now-playing-artwork'),
              title: title,
              playing: _playing,
              isRadio: isRadioNow,
              surahNumber: isRadioNow ? null : surah,
              subtitle: reciterName,
              imageUrl: imageUrl,
              dataSaver: _dataSaver,
              buffering: _buffering,
            ),
          ),
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    reciterName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: isRadioNow
                    ? scheme.errorContainer
                    : scheme.secondaryContainer,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                sourceLabel,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: isRadioNow
                      ? scheme.onErrorContainer
                      : scheme.onSecondaryContainer,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (isRadioNow)
          _buildLiveStatusBar()
        else
          _buildRecordedProgress(
            canSeek: hasItem && maxMs > 0,
            elapsed: elapsed,
            remaining: remaining,
            sliderValue: sliderValue,
            maxMs: maxMs,
          ),
        const SizedBox(height: 10),
        _buildPlayerControls(
          isRadioNow: isRadioNow,
          canNavigate: hasItem && !isRadioNow,
        ),
        const SizedBox(height: 14),
        _buildQuickActions(isRadioNow: isRadioNow, surah: surah),
        if (showVolume) ...[const SizedBox(height: 12), _buildVolumeControl()],
        if (_hifzActive && !isRadioNow) ...[
          const SizedBox(height: 12),
          _hifzPanel(),
        ],
      ],
    );
  }

  Widget _buildRecordedProgress({
    required bool canSeek,
    required Duration elapsed,
    required Duration? remaining,
    required int sliderValue,
    required int maxMs,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final sliderMax = maxMs > 0 ? maxMs.toDouble() : 1.0;
    final sliderVal = sliderValue.toDouble().clamp(0.0, sliderMax).toDouble();
    return Column(
      children: [
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 4,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 18),
          ),
          child: Slider(
            key: const Key('player-progress-slider'),
            value: sliderVal,
            max: sliderMax,
            onChanged: canSeek
                ? (v) => setState(() => _dragPositionMs = v.round())
                : null,
            onChangeEnd: canSeek
                ? (v) async {
                    setState(() => _dragPositionMs = null);
                    await audioHandler.seek(Duration(milliseconds: v.round()));
                  }
                : null,
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                formatPlaybackTime(elapsed),
                style: theme.textTheme.labelMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              Text(
                remaining == null
                    ? '--:--'
                    : '-${formatPlaybackTime(remaining)}',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLiveStatusBar() {
    final station = _selectedRadio;
    final kbps = _activeRadioKbps > 0
        ? _activeRadioKbps
        : (station?.bitrateFor(dataSaver: _dataSaver) ?? 0);
    return Container(
      key: const Key('player-live-status'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [NoorColors.teal, Color(0xFF0B4F5C)],
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          PulsingLiveBadge(active: _playing),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _buffering
                      ? 'جارٍ الاتصال بالبث…'
                      : _playing
                      ? 'البث المباشر يعمل الآن'
                      : 'البث المباشر متوقف مؤقتًا',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
                if (_isLiveRadio && kbps > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: _RadioDataCounter(
                      bitrateKbps: kbps,
                      base: _radioListened,
                      segmentStart: _radioSegmentStart,
                      color: Colors.white70,
                    ),
                  )
                else if (_buffering)
                  const Padding(
                    padding: EdgeInsets.only(top: 4),
                    child: SizedBox(
                      height: 2,
                      child: LinearProgressIndicator(
                        backgroundColor: Colors.white24,
                        color: Colors.white,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          AnimatedAudioBars(playing: _playing, height: 22, color: Colors.white),
        ],
      ),
    );
  }

  Widget _buildPlayerControls({
    required bool isRadioNow,
    required bool canNavigate,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _RoundControlButton(
          key: const Key('player-prev'),
          tooltip: 'السابق',
          icon: Icons.skip_previous_rounded,
          onPressed: canNavigate ? audioHandler.skipToPrevious : null,
        ),
        _RoundControlButton(
          key: const Key('player-rewind'),
          tooltip: 'رجوع 10 ثوانٍ',
          icon: Icons.replay_10_rounded,
          size: 52,
          onPressed: isRadioNow
              ? null
              : () => _seekBy(const Duration(seconds: -10)),
        ),
        _PlayPauseCircle(
          key: const Key('player-play-pause'),
          playing: _playing,
          buffering: _buffering && !_playing,
          onPressed: _buffering && !_playing ? null : _togglePlayPause,
        ),
        _RoundControlButton(
          key: const Key('player-forward'),
          tooltip: 'تقدّم 10 ثوانٍ',
          icon: Icons.forward_10_rounded,
          size: 52,
          onPressed: isRadioNow
              ? null
              : () => _seekBy(const Duration(seconds: 10)),
        ),
        _RoundControlButton(
          key: const Key('player-next'),
          tooltip: 'التالي',
          icon: Icons.skip_next_rounded,
          onPressed: canNavigate ? audioHandler.skipToNext : null,
        ),
      ],
    );
  }

  Widget _buildQuickActions({required bool isRadioNow, int? surah}) {
    final loopLabel = _loop == LoopMode.one
        ? 'آية واحدة'
        : _loop == LoopMode.all
        ? 'الكل'
        : 'إيقاف';
    final speedText = _speed == _speed.roundToDouble()
        ? '${_speed.toStringAsFixed(0)}x'
        : '${_speed.toStringAsFixed(2)}x';
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.center,
      children: [
        _QuickActionChip(
          key: const Key('player-repeat'),
          icon: _loop == LoopMode.one
              ? Icons.repeat_one_rounded
              : Icons.repeat_rounded,
          label: _hifzActive
              ? 'تكرار الحفظ: $loopLabel'
              : 'التكرار: $loopLabel',
          active: _loop != LoopMode.off,
          onPressed: _cycleLoop,
        ),
        _QuickActionChip(
          key: const Key('player-speed'),
          icon: Icons.speed_rounded,
          label: 'السرعة $speedText',
          onPressed: isRadioNow ? null : _cycleSpeed,
        ),
        _QuickActionChip(
          key: const Key('player-sleep'),
          icon: _sleepMinutes > 0
              ? Icons.bedtime_rounded
              : Icons.bedtime_outlined,
          label: _sleepMinutes > 0 ? 'النوم: $_sleepMinutes د' : 'مؤقت النوم',
          active: _sleepMinutes > 0,
          onPressed: _pickSleepTimer,
        ),
        _QuickActionChip(
          key: const Key('player-open-quran'),
          icon: Icons.menu_book_outlined,
          label: 'فتح في المصحف',
          onPressed: surah == null
              ? null
              : () => NoorLinkBus.instance.openQuranAyah(surah, ayahNumber: 1),
        ),
      ],
    );
  }

  Widget _buildVolumeControl() {
    final muted = _volume <= 0.001;
    final theme = Theme.of(context);
    return Row(
      key: const Key('player-volume-row'),
      children: [
        IconButton(
          key: const Key('player-mute'),
          tooltip: muted ? 'تشغيل الصوت' : 'كتم الصوت (Ctrl+M)',
          onPressed: _toggleMute,
          icon: Icon(
            muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
          ),
        ),
        Expanded(
          child: Slider(
            key: const Key('player-volume-slider'),
            value: _volume.clamp(0.0, 1.0).toDouble(),
            onChanged: (v) async {
              setState(() {
                _volume = v;
                if (v > 0) _previousVolume = v;
              });
              await audioHandler.setVolume(v);
            },
          ),
        ),
        SizedBox(
          width: 40,
          child: Text(
            '${(_volume * 100).round()}%',
            textAlign: TextAlign.center,
            style: theme.textTheme.labelSmall,
          ),
        ),
      ],
    );
  }
}

class _RadioDataCounter extends StatefulWidget {
  const _RadioDataCounter({
    required this.bitrateKbps,
    required this.base,
    required this.segmentStart,
    this.color,
  });

  /// معدل البت الفعلي للبث النشط.
  final int bitrateKbps;

  /// الزمن المتراكم قبل المقطع الحالي.
  final Duration base;

  /// بداية المقطع الحالي، أو null إن كان البث متوقفًا مؤقتًا.
  final DateTime? segmentStart;

  /// لون النص عند وضعه فوق خلفية ملوّنة.
  final Color? color;

  @override
  State<_RadioDataCounter> createState() => _RadioDataCounterState();
}

class _RadioDataCounterState extends State<_RadioDataCounter> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant _RadioDataCounter oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.segmentStart != widget.segmentStart) _syncTicker();
  }

  void _syncTicker() {
    _ticker?.cancel();
    _ticker = null;
    if (widget.segmentStart == null) return;
    // تحديث العدّاد وحده دون إعادة بناء بقية الشاشة.
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Duration get _elapsed {
    final start = widget.segmentStart;
    if (start == null) return widget.base;
    return widget.base + DateTime.now().difference(start);
  }

  @override
  Widget build(BuildContext context) {
    final text = formatEstimatedData(
      bitrateKbps: widget.bitrateKbps,
      elapsed: _elapsed,
    );
    return Text(
      'الاستهلاك التقديري: $text',
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
        color: widget.color ?? Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    );
  }
}

/// شريط التبويبات الفرعية الثلاثة لشاشة الصوتيات، يتسع لثلاثة عناوين كاملة
/// حتى على الشاشات الضيّقة (320dp) دون تمرير أفقي أو اقتطاع.
class _AudioSubTabBar extends StatelessWidget {
  const _AudioSubTabBar({required this.selected, required this.onSelected});

  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const tabs = <(String, IconData, String)>[
      ('player', Icons.graphic_eq_rounded, 'المشغّل الآن'),
      ('recitations', Icons.menu_book_outlined, 'السور والتلاوات'),
      ('radio', Icons.radio_outlined, 'الإذاعات المباشرة'),
    ];
    return Container(
      key: const Key('audio-sub-tabs'),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        children: [
          for (final tab in tabs)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: _AudioSubTabButton(
                  key: Key('audio-sub-tab-${tab.$1}'),
                  icon: tab.$2,
                  label: tab.$3,
                  selected: selected == tab.$1,
                  onTap: () => onSelected(tab.$1),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AudioSubTabButton extends StatelessWidget {
  const _AudioSubTabButton({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: selected ? scheme.primaryContainer : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    icon,
                    size: 18,
                    color: selected
                        ? scheme.onPrimaryContainer
                        : scheme.onSurfaceVariant,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      height: 1.25,
                      fontWeight: FontWeight.w700,
                      color: selected
                          ? scheme.onPrimaryContainer
                          : scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// زر دائري للتحكم في المشغّل (السابق/التالي/±10 ثوانٍ) بمساحة لمس ≥ 48dp.
class _RoundControlButton extends StatelessWidget {
  const _RoundControlButton({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.size = 48,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: IconButton(
        onPressed: onPressed,
        icon: Icon(icon, size: size * 0.5),
        style: IconButton.styleFrom(
          minimumSize: Size(size, size),
          fixedSize: Size(size, size),
          backgroundColor: scheme.surfaceContainerHighest.withValues(
            alpha: 0.75,
          ),
          foregroundColor: scheme.onSurface,
          disabledForegroundColor: scheme.onSurface.withValues(alpha: 0.3),
        ),
      ),
    );
  }
}

/// زر التشغيل/الإيقاف البارز في منتصف أدوات التحكم.
class _PlayPauseCircle extends StatelessWidget {
  const _PlayPauseCircle({
    super.key,
    required this.playing,
    required this.buffering,
    required this.onPressed,
  });

  final bool playing;
  final bool buffering;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final label = playing ? 'إيقاف مؤقت' : 'تشغيل';
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        child: Material(
          color: scheme.primary,
          shape: const CircleBorder(),
          elevation: 5,
          shadowColor: Colors.black38,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onPressed,
            child: SizedBox(
              width: 68,
              height: 68,
              child: Center(
                child: buffering
                    ? SizedBox(
                        width: 26,
                        height: 26,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.6,
                          color: scheme.onPrimary,
                        ),
                      )
                    : Icon(
                        playing
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        size: 38,
                        color: scheme.onPrimary,
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// زر سريع بشكل كبسولة (التكرار، السرعة، مؤقت النوم، فتح المصحف).
class _QuickActionChip extends StatelessWidget {
  const _QuickActionChip({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.active = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: label,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 18),
        label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          foregroundColor: active
              ? scheme.onSecondaryContainer
              : scheme.onSurface,
          backgroundColor: active ? scheme.secondaryContainer : null,
          side: BorderSide(
            color: active ? scheme.secondary : scheme.outlineVariant,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
        ),
      ),
    );
  }
}

class DownloadsPage extends StatefulWidget {
  const DownloadsPage({super.key});

  @override
  State<DownloadsPage> createState() => _DownloadsPageState();
}

class _ReciterDownloadsGroup {
  _ReciterDownloadsGroup({
    required this.reciterKey,
    required this.reciterName,
    required this.files,
  });

  final String reciterKey;
  final String reciterName;
  final List<_DownloadedSurahFile> files;

  int get totalBytes => files.fold<int>(0, (a, f) => a + f.bytes);
}

class _DownloadedSurahFile {
  const _DownloadedSurahFile({
    required this.surahNumber,
    required this.file,
    required this.bytes,
  });

  final int surahNumber;
  final File file;
  final int bytes;
}

class _DownloadsPageState extends State<DownloadsPage> {
  bool _loading = true;
  List<_ReciterDownloadsGroup> _groups = const [];
  List<DownloadItem> _queueItems = const [];
  int _totalBytes = 0;
  int _totalFiles = 0;
  StreamSubscription<DownloadItem>? _queueSub;

  @override
  void initState() {
    super.initState();
    _queueSub = downloadService.changes.stream.listen(
      (_) => _load(showLoading: false),
    );
    _load();
  }

  @override
  void dispose() {
    _queueSub?.cancel();
    super.dispose();
  }

  String _formatBytes(int bytes) {
    if (bytes >= 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} جيجابايت';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} ميجابايت';
  }

  Future<void> _load({bool showLoading = true}) async {
    if (showLoading && mounted) setState(() => _loading = true);
    try {
      final base = await getApplicationDocumentsDirectory();
      final recitationsDir = Directory(
        '${base.path}${Platform.pathSeparator}recitations',
      );
      final catalog = await reciterCatalogService.load();
      final nameByKey = <String, String>{
        for (final r in catalog.reciters) r.id: '${r.nameAr} — ${r.styleAr}',
      };

      final groups = <_ReciterDownloadsGroup>[];
      var totalBytes = 0;
      var totalFiles = 0;

      if (await recitationsDir.exists()) {
        final entities = await recitationsDir.list(followLinks: false).toList();
        final dirs = entities.whereType<Directory>().toList()
          ..sort((a, b) => a.path.compareTo(b.path));
        for (final dir in dirs) {
          final reciterKey = dir.path.split(Platform.pathSeparator).last;
          final files = <_DownloadedSurahFile>[];
          await for (final ent in dir.list(followLinks: false)) {
            if (ent is! File) continue;
            final name = ent.path
                .split(Platform.pathSeparator)
                .last
                .toLowerCase();
            if (!name.endsWith('.mp3')) continue;
            final surahNum = int.tryParse(name.replaceAll('.mp3', ''));
            if (surahNum == null || surahNum < 1 || surahNum > 114) continue;
            try {
              final len = await ent.length();
              if (len <= 10 * 1024) continue;
              files.add(
                _DownloadedSurahFile(
                  surahNumber: surahNum,
                  file: ent,
                  bytes: len,
                ),
              );
              totalBytes += len;
              totalFiles++;
            } catch (_) {}
          }
          if (files.isEmpty) continue;
          files.sort((a, b) => a.surahNumber.compareTo(b.surahNumber));
          final reciterName = nameByKey[reciterKey] ?? reciterKey;
          groups.add(
            _ReciterDownloadsGroup(
              reciterKey: reciterKey,
              reciterName: reciterName,
              files: files,
            ),
          );
        }
      }

      List<DownloadItem> queueItems = const [];
      try {
        final items = await downloadService.database.downloads();
        queueItems = items
            .where(
              (i) =>
                  i.status != DownloadStatus.done ||
                  i.localPath.isEmpty ||
                  !File(i.localPath).existsSync(),
            )
            .toList();
      } catch (_) {}

      if (!mounted) return;
      setState(() {
        _groups = groups;
        _queueItems = queueItems;
        _totalBytes = totalBytes;
        _totalFiles = totalFiles;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _groups = const [];
        _queueItems = const [];
        _totalBytes = 0;
        _totalFiles = 0;
        _loading = false;
      });
    }
  }

  Future<void> _playOffline(
    _ReciterDownloadsGroup group,
    _DownloadedSurahFile f,
  ) async {
    final track = AudioTrack(
      id: '${group.reciterKey}_${f.surahNumber}',
      title: surahNameAr(f.surahNumber),
      subtitle: group.reciterName,
      url: '',
      localPath: f.file.path,
    );
    await audioHandler.playTracks([track], index: 0);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('يتم تشغيل ${surahNameAr(f.surahNumber)} بدون إنترنت'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _deleteSurah(
    _ReciterDownloadsGroup group,
    _DownloadedSurahFile f,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف السورة'),
        content: Text(
          'هل تريد حذف ${surahNameAr(f.surahNumber)} من تحميلات ${group.reciterName}؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      if (await f.file.exists()) await f.file.delete();
    } catch (_) {}
    try {
      final items = await downloadService.database.downloads();
      for (final i in items) {
        if (i.reciterKey == group.reciterKey &&
            i.surahNumber == f.surahNumber) {
          await downloadService.database.deleteDownload(i.id);
        }
      }
    } catch (_) {}
    await _load();
  }

  Future<void> _deleteReciter(_ReciterDownloadsGroup group) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف تحميلات القارئ'),
        content: Text(
          'هل تريد حذف جميع تحميلات ${group.reciterName} (${group.files.length} سورة)؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await downloadService.deleteReciterDownloads(group.reciterKey);
    await _load();
  }

  Future<void> _deleteAll() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف جميع التحميلات'),
        content: Text(
          'سيتم حذف جميع التلاوات المحمّلة (${_formatBytes(_totalBytes)}). هل تريد المتابعة؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف الكل'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await downloadService.deleteAllDownloads();
    await _load();
  }

  Widget _buildQueueCard() {
    final active = _queueItems
        .where((i) => i.status == DownloadStatus.downloading)
        .toList();
    final queued = _queueItems
        .where((i) => i.status == DownloadStatus.queued)
        .toList();
    final failed = _queueItems
        .where((i) => i.status == DownloadStatus.failed)
        .toList();
    final paused = _queueItems
        .where((i) => i.status == DownloadStatus.paused)
        .toList();
    final total = active.length + queued.length + failed.length + paused.length;
    final remaining = active.length + queued.length;
    final activeItem = active.isNotEmpty ? active.first : null;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'حالة طابور التحميل',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text('الإجمالي غير المكتمل: $total • المتبقي: $remaining'),
            if (failed.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'فشل: ${failed.length}',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            if (paused.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('متوقف مؤقتًا: ${paused.length}'),
              ),
            if (activeItem != null) ...[
              const SizedBox(height: 10),
              Text(
                'السورة الحالية: ${surahNameAr(activeItem.surahNumber)} (${(activeItem.progress * 100).clamp(0, 100).toStringAsFixed(0)}%)',
              ),
              const SizedBox(height: 6),
              LinearProgressIndicator(
                value: activeItem.progress.clamp(0.0, 1.0).toDouble(),
              ),
            ],
            if (failed.isNotEmpty) ...[
              const SizedBox(height: 10),
              const Text('العناصر الفاشلة:'),
              for (final item in failed.take(5))
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    '• ${surahNameAr(item.surahNumber)}: ${item.error ?? 'تعذّر التحميل'}',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                      fontSize: 12,
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('التحميلات'),
        actions: [
          if (_groups.isNotEmpty)
            IconButton(
              tooltip: 'حذف جميع التحميلات',
              onPressed: _deleteAll,
              icon: const Icon(Icons.delete_sweep_outlined),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'إجمالي التحميلات: $_totalFiles سورة',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 4),
                          Text('الحجم المستخدم: ${_formatBytes(_totalBytes)}'),
                          if (_groups.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            OutlinedButton.icon(
                              onPressed: _deleteAll,
                              icon: const Icon(Icons.delete_outline),
                              label: const Text('حذف جميع التحميلات'),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  if (_queueItems.isNotEmpty) _buildQueueCard(),
                  if (_groups.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: 48),
                      child: Center(
                        child: Text('لا توجد تحميلات محفوظة حالياً.'),
                      ),
                    )
                  else
                    ..._groups.map(
                      (group) => Card(
                        clipBehavior: Clip.antiAlias,
                        child: ExpansionTile(
                          leading: const Icon(Icons.folder_outlined),
                          title: Text(
                            group.reciterName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            '${group.files.length} / 114 سورة • ${_formatBytes(group.totalBytes)}',
                          ),
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                              child: Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: TextButton.icon(
                                  onPressed: () => _deleteReciter(group),
                                  icon: const Icon(Icons.delete_outline),
                                  label: const Text('حذف تحميلات القارئ'),
                                ),
                              ),
                            ),
                            const Divider(height: 1),
                            for (final f in group.files)
                              ListTile(
                                leading: const Icon(Icons.audio_file_outlined),
                                title: Text(surahNameAr(f.surahNumber)),
                                subtitle: Text(_formatBytes(f.bytes)),
                                onTap: () => _playOffline(group, f),
                                trailing: IconButton(
                                  tooltip: 'حذف',
                                  icon: const Icon(Icons.delete_outline),
                                  onPressed: () => _deleteSurah(group, f),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}
