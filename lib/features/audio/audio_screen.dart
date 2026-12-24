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
  const AudioScreen({super.key});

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
  audio_service.MediaItem? _mediaItem;
  double _progress = 0;
  double _speed = 1;
  LoopMode _loop = LoopMode.off;
  bool _playing = false;
  final Set<int> _downloadingSurah = <int>{};
  Duration _position = Duration.zero;
  Duration? _duration;
  bool _miniExpanded = false;
  // Hifz repeat state
  bool _hifzActive = false;
  int _hifzSurah = 1;
  int _hifzFrom = 1;
  int _hifzTo = 1;
  int _hifzRepeat = 3; // 0 = infinite
  int _hifzCurrentAyah = 0;
  List<Ayah> _hifzAyahs = const [];
  // Live radio state
  String _audioMode = 'recitations'; // recitations | radio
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
  // آخر مستوى صوت قبل الكتم عبر اختصار المفاتيح.
  double _previousVolume = 1.0;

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
    });
    audioHandler.playingStream.listen((v) {
      if (!mounted) return;
      final elapsed = _radioElapsed;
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
      });
    });
    audioHandler.positionStream.listen((v) {
      if (mounted) setState(() => _position = v);
    });
    audioHandler.durationStream.listen((v) {
      if (mounted) setState(() => _duration = v);
    });
    audioHandler.loopModeStream.listen((v) {
      if (mounted) setState(() => _loop = v);
    });
    audioHandler.speedStream.listen((v) {
      if (mounted) setState(() => _speed = v);
    });
    AppPrefs.radioDataSaver().then((v) {
      if (mounted) setState(() => _dataSaver = v);
    });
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
    _bus.removeListener(_onLink);
    RemoteConfigService.instance.revision.removeListener(_onRemoteConfig);
    _sub?.cancel();
    _detailsSub?.cancel();
    _mediaSub?.cancel();
    _sleepTimer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final catalog = await reciterCatalogService.load();
      final disabled = RemoteConfigService.instance.disabledReciters.toSet();
      final reciters = catalog.reciters
          .where((r) => !disabled.contains(r.id))
          .toList();
      if (reciters.isEmpty) throw const ServerFailure();

      final savedKey = await AppPrefs.lastReciter();
      final validKeys = reciters.map((r) => r.id).toSet();
      final chosenKey = (savedKey != null && validKeys.contains(savedKey))
          ? savedKey
          : reciters.first.id;

      RadioCatalog radioCatalog;
      try {
        radioCatalog = await radioCatalogService.load();
      } catch (_) {
        radioCatalog = const RadioCatalog(version: 1, stations: []);
      }

      if (!mounted) return;
      setState(() {
        _reciters = reciters;
        _selectedKey = chosenKey;
        _radioStations = radioCatalog.stations;
        _selectedRadioId ??= radioCatalog.stations.isNotEmpty
            ? radioCatalog.stations.first.id
            : null;
        _loading = false;
      });
      await _refreshDownloads();
      _handlePendingIntent();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e is AppFailure ? e : const ServerFailure();
      });
    }
  }

  Future<void> _refreshDownloads() async {
    final items = await downloadService.database.downloads();
    final verified = <DownloadItem>[];
    for (final item in items) {
      if (item.status == DownloadStatus.done &&
          item.localPath.isNotEmpty &&
          !await File(item.localPath).exists()) {
        final missing = item
          ..status = DownloadStatus.failed
          ..localPath = ''
          ..error = 'الملف المحمّل غير موجود. أعد التحميل.';
        await downloadService.database.saveDownload(missing);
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

  Future<void> _playSurah(int surah) async {
    final r = _selected;
    if (r == null) return;
    _cancelSleepTimer();
    await AppPrefs.setLastRecitation(surah);
    setState(() {
      _isLiveRadio = false;
      _radioListened = Duration.zero;
      _radioSegmentStart = null;
      _activeRadioKbps = 0;
    });
    final tracks = _tracks();
    final index = tracks.indexWhere((t) => t.id == '${r.id}_$surah');
    await audioHandler.playTracks(tracks, index: index < 0 ? 0 : index);
  }

  void _onLink() {
    final openAudio = _bus.consume<OpenAudioIntent>();
    if (openAudio != null) {
      final reciterId = openAudio.reciterId;
      if (reciterId != null) _selectReciterById(reciterId);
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
                  selected ? Icons.radio_button_checked : Icons.radio_button_off,
                ),
                title: Text(reciter.nameAr),
                subtitle: reciter.styleAr.isEmpty ? null : Text(reciter.styleAr),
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
    final current = audioHandler.volume;
    if (current > 0) {
      _previousVolume = current;
      await audioHandler.setVolume(0);
    } else {
      await audioHandler.setVolume(_previousVolume);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const LoadingView('جارٍ تحميل قائمة القرّاء');
    if (_error != null) return ErrorView(failure: _error!, onRetry: _load);

    final r = _selected;
    final done = _downloads
        .where((d) => d.status == DownloadStatus.done)
        .length;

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
          child: SegmentedButton<String>(
            segments: const [
              ButtonSegment<String>(
                value: 'recitations',
                label: Text('السور والتلاوات'),
                icon: Icon(Icons.menu_book_outlined),
              ),
              ButtonSegment<String>(
                value: 'radio',
                label: Text('الإذاعات المباشرة'),
                icon: Icon(Icons.radio_outlined),
              ),
            ],
            selected: {_audioMode},
            onSelectionChanged: (sel) => setState(() => _audioMode = sel.first),
            showSelectedIcon: false,
          ),
        ),
        if (_audioMode == 'recitations') ...[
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
                : NotificationListener<ScrollNotification>(
                    onNotification: (notification) {
                      if (_miniExpanded &&
                          notification is ScrollUpdateNotification) {
                        setState(() => _miniExpanded = false);
                      }
                      return false;
                    },
                    child: CustomScrollView(
                      slivers: [
                        if (_progress > 0 && _progress < 1)
                          SliverToBoxAdapter(
                            child: LinearProgressIndicator(value: _progress),
                          ),
                        if (_hifzActive)
                          SliverToBoxAdapter(child: _hifzPanel()),
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(12, 8, 12, 180),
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
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                );
                                trailing = const SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                );
                              } else if (failed) {
                                leading = Icon(
                                  Icons.warning_amber_rounded,
                                  color: Theme.of(context).colorScheme.error,
                                );
                                trailing = ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 104,
                                  ),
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
                              return Card(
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
          ),
        ] else
          Expanded(child: _buildRadioView()),
        _miniPlayer(),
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
        const SingleActivator(LogicalKeyboardKey.arrowDown, control: true): () =>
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
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 180),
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

  Widget _miniPlayer() {
    return TapRegion(
      onTapOutside: (_) {
        if (_miniExpanded) setState(() => _miniExpanded = false);
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _miniExpanded = !_miniExpanded),
        child: SafeArea(
          top: false,
          child: Container(
            constraints: BoxConstraints(
              minHeight: 66,
              maxHeight: _miniExpanded ? 66 + 110 : 66,
            ),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(20),
              ),
            ),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _mediaItem?.title ?? 'لا يوجد مقطع مشغّل',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          if (_mediaItem?.artist != null &&
                              _mediaItem!.artist!.isNotEmpty)
                            Text(
                              _mediaItem!.artist!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (_isLiveRadio)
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
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onErrorContainer,
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                      )
                    else
                      Text(
                        '${formatPlaybackTime(_position)} / ${_duration == null ? '--:--' : formatPlaybackTime(_duration!)}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    const SizedBox(width: 8),
                    IconButton.filledTonal(
                      onPressed: _buffering && !_playing
                          ? null
                          : () {
                              if (_isLiveRadio) {
                                final station = _selectedRadio;
                                if (station != null) {
                                  _toggleRadioPlayback(station);
                                  return;
                                }
                              }
                              _playing
                                  ? audioHandler.pause()
                                  : audioHandler.play();
                            },
                      icon: _buffering
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Icon(_playing ? Icons.pause : Icons.play_arrow),
                    ),
                  ],
                ),
                if (_miniExpanded) ...[
                  if (_isLiveRadio && _activeRadioKbps > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: _RadioDataCounter(
                        bitrateKbps: _activeRadioKbps,
                        base: _radioListened,
                        segmentStart: _radioSegmentStart,
                      ),
                    ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      IconButton(
                        tooltip: 'السابق',
                        onPressed: audioHandler.skipToPrevious,
                        icon: const Icon(Icons.skip_previous, size: 20),
                      ),
                      IconButton(
                        tooltip: 'التالي',
                        onPressed: audioHandler.skipToNext,
                        icon: const Icon(Icons.skip_next, size: 20),
                      ),
                      if (!_isLiveRadio && surahOfMediaItem(_mediaItem) != null)
                        IconButton(
                          tooltip: 'فتح المصحف',
                          onPressed: () => NoorLinkBus.instance.openQuranAyah(
                            surahOfMediaItem(_mediaItem)!,
                            ayahNumber: 1,
                          ),
                          icon: const Icon(Icons.menu_book_outlined, size: 20),
                        ),
                      if (!_isLiveRadio)
                        IconButton(
                          tooltip: 'سرعة التشغيل',
                          onPressed: () {
                            final next = _speed >= 2 ? 0.75 : _speed + 0.25;
                            audioHandler.setSpeed(next);
                          },
                          icon: Text(
                            '${_speed.toStringAsFixed(2)}x',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      IconButton(
                        tooltip:
                            'التكرار: ${_loop == LoopMode.off
                                ? 'إيقاف'
                                : _loop == LoopMode.all
                                ? 'الكل'
                                : 'واحد'}',
                        onPressed: () {
                          final next = _loop == LoopMode.off
                              ? LoopMode.all
                              : _loop == LoopMode.all
                              ? LoopMode.one
                              : LoopMode.off;
                          audioHandler.setLoopMode(next);
                        },
                        icon: Icon(
                          _loop == LoopMode.one
                              ? Icons.repeat_one
                              : Icons.repeat,
                          size: 20,
                          color: _loop == LoopMode.off
                              ? Theme.of(context).colorScheme.outline
                              : null,
                        ),
                      ),
                      if (_isLiveRadio)
                        PopupMenuButton<int>(
                          tooltip: 'مؤقت النوم',
                          initialValue: _sleepMinutes,
                          onSelected: _setSleepTimer,
                          itemBuilder: (_) => [
                            for (final m in const [0, 15, 30, 60])
                              PopupMenuItem(
                                value: m,
                                child: Text(
                                  m == 0 ? 'إيقاف المؤقت' : '$m دقيقة',
                                ),
                              ),
                          ],
                          icon: Icon(
                            _sleepMinutes > 0
                                ? Icons.bedtime
                                : Icons.bedtime_outlined,
                            size: 20,
                            color: _sleepMinutes > 0
                                ? Theme.of(context).colorScheme.primary
                                : null,
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RadioDataCounter extends StatefulWidget {
  const _RadioDataCounter({
    required this.bitrateKbps,
    required this.base,
    required this.segmentStart,
  });

  /// معدل البت الفعلي للبث النشط.
  final int bitrateKbps;

  /// الزمن المتراكم قبل المقطع الحالي.
  final Duration base;

  /// بداية المقطع الحالي، أو null إن كان البث متوقفًا مؤقتًا.
  final DateTime? segmentStart;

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
      style: Theme.of(context).textTheme.bodySmall
          ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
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
  int _totalBytes = 0;
  int _totalFiles = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  String _formatBytes(int bytes) {
    if (bytes >= 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} جيجابايت';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} ميجابايت';
  }

  Future<void> _load() async {
    setState(() => _loading = true);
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

      if (!mounted) return;
      setState(() {
        _groups = groups;
        _totalBytes = totalBytes;
        _totalFiles = totalFiles;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _groups = const [];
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
