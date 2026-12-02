import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart' as audio_service;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/constants.dart';
import '../../core/di.dart';
import '../../core/failures.dart';
import '../../core/l10n.dart';
import '../../core/models.dart';
import '../../core/prefs.dart';
import 'package:just_audio/just_audio.dart';

import '../../core/surah_names.dart';
import '../../core/theme/noor_theme.dart';
import '../../services/audio_handler.dart';
import '../../widgets/common.dart';
import 'download_controls.dart';
import 'labeled_dropdown.dart';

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
  List<Reciter> _reciters = [];
  String? _selectedKey;
  Moshaf? _moshaf;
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

  @override
  void initState() {
    super.initState();
    _sub = downloadService.changes.stream.listen((_) => _refreshDownloads());
    _detailsSub = downloadService.detailsRequested.stream.listen((_) {
      _openDownloads();
    });
    _mediaSub = audioHandler.mediaItem.listen((item) {
      if (!mounted) return;
      setState(() {
        _mediaItem = item;
        final id = item?.id ?? '';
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
      if (mounted) setState(() => _playing = v);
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
    _sub?.cancel();
    _detailsSub?.cancel();
    _mediaSub?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final raw = await api.getJson(
        AppConstants.mp3QuranReciters,
        scope: 'قائمة القراء',
      );
      final list = (raw['reciters'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(Reciter.fromJson)
          .toList();
      final matched = <Reciter>[];
      for (final seed in kReciterSeeds) {
        final found = list.where((r) => seed.matches(r.name)).firstOrNull;
        if (found != null) matched.add(found);
      }
      if (matched.isEmpty) throw const ServerFailure();

      final savedKey = await AppPrefs.lastReciter();
      final key = kReciterSeeds
          .where((s) => matched.any((r) => s.matches(r.name)))
          .map((s) => s.key)
          .firstOrNull;
      final validKeys = matched
          .map((r) => kReciterSeeds.where((s) => s.matches(r.name)).firstOrNull)
          .whereType<ReciterSeed>()
          .map((s) => s.key)
          .toSet();
      final chosenKey = (savedKey != null && validKeys.contains(savedKey))
          ? savedKey
          : key ?? kReciterSeeds.first.key;
      final seed =
          kReciterSeeds.where((s) => s.key == chosenKey).firstOrNull ??
          kReciterSeeds.first;
      final chosen =
          matched.where((r) => seed.matches(r.name)).firstOrNull ??
          matched.first;
      final hafs = chosen.moshafs.where((m) => m.isHafs).toList();
      final murattal = hafs.where((m) => m.isMurattal).firstOrNull;
      final savedId = await AppPrefs.lastMoshaf();
      // نفضّل اختيار المستخدم المحفوظ، ثم المرتل، ثم أول رواية حفص متاحة.
      final moshaf =
          hafs.where((m) => m.id == savedId).firstOrNull ??
          murattal ??
          (hafs.isEmpty ? null : hafs.first);
      if (moshaf != null && !moshaf.isPlayable) {
        throw const MessageFailure(
          'روابط هذه الرواية غير صالحة في المصدر. حاول تحديث القائمة.',
        );
      }

      if (!mounted) return;
      setState(() {
        _reciters = matched;
        _selectedKey = chosenKey;
        _moshaf = moshaf;
        _loading = false;
      });
      await _refreshDownloads();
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
          ..error = 'ملف التحميل غير موجود. أعد المحاولة.';
        await downloadService.database.saveDownload(missing);
        verified.add(missing);
      } else {
        verified.add(item);
      }
    }
    if (!mounted) return;
    setState(() => _downloads = verified);
  }

  Reciter? get _currentReciter {
    final seed = kReciterSeeds.where((s) => s.key == _selectedKey).firstOrNull;
    if (seed == null) return null;
    return _reciters.where((r) => seed.matches(r.name)).firstOrNull;
  }

  Future<void> _selectReciter(String? key) async {
    if (key == null) return;
    final seed = kReciterSeeds.firstWhere((s) => s.key == key);
    final reciter = _reciters.where((r) => seed.matches(r.name)).firstOrNull;
    final moshafs = reciter?.moshafs.where((m) => m.isHafs).toList() ?? [];
    setState(() {
      _selectedKey = key;
      _moshaf =
          moshafs.where((m) => m.isMurattal).firstOrNull ??
          (moshafs.isEmpty ? null : moshafs.first);
    });
    await AppPrefs.setLastReciter(key);
    if (_moshaf != null) await AppPrefs.setLastMoshaf(_moshaf!.id);
    await _refreshDownloads();
  }

  DownloadItem? _downloadFor(int surah) {
    final m = _moshaf;
    if (m == null) return null;
    return _downloads
        .where((d) => d.moshafId == m.id && d.surahNumber == surah)
        .firstOrNull;
  }

  bool _isDownloaded(int surah) {
    final m = _moshaf;
    if (m == null) return false;
    return _downloads.any(
      (d) =>
          d.moshafId == m.id &&
          d.surahNumber == surah &&
          d.status == DownloadStatus.done &&
          d.localPath.isNotEmpty &&
          File(d.localPath).existsSync(),
    );
  }

  List<AudioTrack> _tracks() {
    final m = _moshaf;
    final r = _currentReciter;
    if (m == null || r == null) return const [];
    return m.surahList.map((n) {
      final downloaded = _downloads
          .where(
            (d) =>
                d.moshafId == m.id &&
                d.surahNumber == n &&
                d.status == DownloadStatus.done &&
                d.localPath.isNotEmpty &&
                File(d.localPath).existsSync(),
          )
          .firstOrNull;
      return AudioTrack(
        id: '${m.id}_$n',
        title: surahNameAr(n),
        subtitle: r.name,
        url: m.surahUrl(n),
        // الملف المحلي أولًا إن وُجد على القرص؛ وإلا بثّ من الإنترنت.
        localPath: downloaded?.localPath ?? '',
      );
    }).toList();
  }

  Future<void> _play(int surah) async {
    final m = _moshaf;
    if (m == null) return;
    final tracks = _tracks();
    final index = tracks.indexWhere((t) => t.id == '${m.id}_$surah');
    await audioHandler.playTracks(tracks, index: index < 0 ? 0 : index);
  }

  Future<void> _downloadOneSurah(int n) async {
    final m = _moshaf;
    final r = _currentReciter;
    if (m == null || r == null || _isDownloaded(n)) return;
    if (!mounted) return;
    setState(() => _downloadingSurah.add(n));
    await downloadService.downloadSurah(
      reciterKey: _selectedKey ?? '',
      reciterName: r.name,
      moshafId: m.id,
      surah: n,
      url: m.surahUrl(n),
    );
    await _refreshDownloads();
    if (!mounted) return;
    setState(() => _downloadingSurah.remove(n));
    // Show error SnackBar if download failed.
    final item = _downloadFor(n);
    if (item != null && item.status == DownloadStatus.failed && item.error?.isNotEmpty == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(item.error!),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _downloadAll() async {
    final m = _moshaf;
    final r = _currentReciter;
    if (m == null || r == null) return;
    setState(() => _progress = 0.01);
    final files = m.surahList
        .map((n) => (url: m.surahUrl(n), surah: n))
        .toList();
    final bytes = await downloadService.estimateTotalBytes(files);
    if (!mounted) return;
    final l10n = NoorL10n.of(context);
    final isIOS = !kIsWeb && Platform.isIOS;
    final isAndroid = !kIsWeb && Platform.isAndroid;
    final lines = <String>[
      bytes == null
          ? kUnknownSizeHint
          : l10n.downloadEstimatedSize(formatDownloadSize(bytes)),
      l10n.downloadSequential(m.surahList.length),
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
          if (isAndroid)
            TextButton(
              onPressed: () => unawaited(openAppSettings()),
              child: Text(l10n.downloadBatterySettings),
            ),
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
      reciterKey: _selectedKey ?? '',
      reciterName: r.name,
      moshafId: m.id,
      surahNumbers: m.surahList,
      urlFor: m.surahUrl,
    );
    await _refreshDownloads();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const LoadingView('جارٍ جلب القرّاء…');
    if (_error != null) return ErrorView(failure: _error!, onRetry: _load);

    final m = _moshaf;
    final hafs = _currentReciter?.moshafs.where((x) => x.isHafs).toList() ?? [];
    final done = _downloads
        .where((d) => d.status == DownloadStatus.done)
        .length;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: LabeledDropdown<String>(
            label: 'القارئ',
            value: _selectedKey,
            options: kReciterSeeds
                .where((s) => _reciters.any((r) => s.matches(r.name)))
                .map((s) => LabeledOption(s.key, s.displayName))
                .toList(),
            onChanged: _selectReciter,
          ),
        ),
        if (hafs.length > 1)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: LabeledDropdown<int>(
              label: 'المصحف / الرواية',
              value: m?.id,
              options: hafs.map((x) => LabeledOption(x.id, x.name)).toList(),
              onChanged: (id) async {
                setState(
                  () => _moshaf = hafs.where((x) => x.id == id).firstOrNull,
                );
                if (id != null) await AppPrefs.setLastMoshaf(id);
                await _refreshDownloads();
              },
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
                      label: const Text('وضع التحفيظ', maxLines: 1, overflow: TextOverflow.ellipsis),
                      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (_progress > 0 && _progress < 1)
          LinearProgressIndicator(value: _progress),
        if (_hifzActive) _hifzPanel(),
        Expanded(
          child: m == null
              ? const EmptyView('لا توجد رواية حفص لهذا القارئ في المصدر.')
              : NotificationListener<ScrollNotification>(
                  onNotification: (notification) {
                    if (_miniExpanded && notification is ScrollUpdateNotification) {
                      setState(() => _miniExpanded = false);
                    }
                    return false;
                  },
                  child: ListView.builder(
                    // مساحة كافية أسفل القائمة حتى لا يغطّي المشغّل المصغّر آخر سورة.
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 180),
                    itemCount: m.surahList.length,
                    itemBuilder: (context, i) {
                      final n = m.surahList[i];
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
                        trailing = Semantics(
                          label: '✓ محمّلة',
                          child: const Icon(Icons.check_circle),
                        );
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
                          tooltip: 'تحميل ${surahNameAr(n)}',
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
                          onTap: () => _play(n),
                          trailing: trailing,
                        ),
                      );
                    },
                  ),
                ),
        ),
        _miniPlayer(),
      ],
    );
  }

  Future<void> _openHifzSheet() async {
    final reciterKey = _selectedKey;
    final reciter = _currentReciter;
    if (reciterKey == null || reciter == null) return;
    final folder = _everyAyahFolderByReciter[reciterKey];
    if (folder == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('وضع الحفظ غير متاح لهذا القارئ حالياً')),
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
                  (i) => DropdownMenuItem(value: i + 1, child: Text('آية ${i + 1}')),
                );
            return Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.of(ctx).viewInsets.bottom),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('نطاق التكرار للحفظ', style: Theme.of(ctx).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Text('اختر نطاق الآيات وعدد مرات التكرار للتلاوة الآية بآية.', style: Theme.of(ctx).textTheme.bodyMedium),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<int>(
                      key: ValueKey('surah-$surah'),
                      initialValue: surah,
                      decoration: const InputDecoration(labelText: 'السورة', border: OutlineInputBorder()),
                      items: List.generate(114, (i) {
                        final n = i + 1;
                        return DropdownMenuItem(value: n, child: Text('$n. ${surahNameAr(n)}'));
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
                            decoration: const InputDecoration(labelText: 'من الآية', border: OutlineInputBorder()),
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
                            decoration: const InputDecoration(labelText: 'إلى الآية', border: OutlineInputBorder()),
                            items: ayahItems(maxAyah),
                            onChanged: (v) => setSheet(() => toAyah = v ?? fromAyah),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<int>(
                      key: ValueKey('repeat-$repeat'),
                      initialValue: repeat,
                      decoration: const InputDecoration(labelText: 'عدد مرات التكرار', border: OutlineInputBorder()),
                      items: const [
                        DropdownMenuItem(value: 1, child: Text('1 مرة')),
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
                          reciterKey: reciterKey,
                          reciterName: reciter.name,
                          surah: surah,
                          fromAyah: fromAyah,
                          toAyah: toAyah,
                          repeat: repeat,
                        );
                      },
                      icon: const Icon(Icons.play_arrow),
                      label: const Text('بدء التكرار'),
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
    required String reciterKey,
    required String reciterName,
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
    for (var r = 0; r < passes; r++) {
      for (var a = start; a <= end; a++) {
        final url = everyAyahUrl(reciterKey, surah, a);
        if (url == null) continue;
        tracks.add(AudioTrack(
          id: 'hifz_${surah}_${a}_$r',
          title: '${surahNameAr(surah)} — الآية $a',
          subtitle: infinite ? '$reciterName • تكرار مستمر' : '$reciterName • تكرار ${r + 1}/$repeat',
          url: url,
        ));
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
    await audioHandler.playTracks(tracks, index: 0);
    await audioHandler.setLoopMode(infinite ? LoopMode.all : LoopMode.off);
    if (!mounted) return;
    final repLabel = infinite ? '∞' : '$repeat';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('بدأ نطاق الحفظ: ${surahNameAr(surah)} الآيات $start-$end ($repLabel)')),
    );
  }

  Widget _hifzPanel() {
    final surahName = surahNameAr(_hifzSurah);
    final current = _hifzCurrentAyah > 0 ? _hifzCurrentAyah : _hifzFrom;
    final rep = _hifzRepeat == 0 ? '∞' : '$_hifzRepeat';
    String ayahText = '';
    try {
      ayahText = _hifzAyahs.firstWhere((a) => a.numberInSurah == current).text;
    } catch (_) {}
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Card(
        color: Theme.of(context).colorScheme.secondaryContainer.withValues(alpha: 0.45),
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
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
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
              Text('$surahName — من الآية $_hifzFrom إلى $_hifzTo • التكرار: $rep'),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.8),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.35)),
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
                      ayahText.isNotEmpty ? ayahText : 'جارٍ تحميل نص الآية…',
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
              maxHeight: _miniExpanded ? 66 + 75 : 66,
            ),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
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
                            _mediaItem?.title ?? 'لم يُشغَّل شيء بعد',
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
                    Text(
                      '${formatPlaybackTime(_position)} / ${_duration == null ? '--:--' : formatPlaybackTime(_duration!)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(width: 8),
                    IconButton.filledTonal(
                      onPressed: () =>
                          _playing ? audioHandler.pause() : audioHandler.play(),
                      icon: Icon(_playing ? Icons.pause : Icons.play_arrow),
                    ),
                  ],
                ),
                if (_miniExpanded) ...[
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      IconButton(
                        tooltip: 'السورة السابقة',
                        onPressed: audioHandler.skipToPrevious,
                        icon: const Icon(Icons.skip_previous, size: 20),
                      ),
                      IconButton(
                        tooltip: 'السورة التالية',
                        onPressed: audioHandler.skipToNext,
                        icon: const Icon(Icons.skip_next, size: 20),
                      ),
                      IconButton(
                        tooltip: 'سرعة التشغيل',
                        onPressed: () {
                          final next = _speed >= 2 ? 0.75 : _speed + 0.25;
                          audioHandler.setSpeed(next);
                        },
                        icon: Text(
                          '${_speed.toStringAsFixed(2)}×',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      IconButton(
                        tooltip: 'تكرار: ${_loop == LoopMode.off ? 'إيقاف' : _loop == LoopMode.all ? 'الكل' : 'واحدة'}',
                        onPressed: () {
                          final next = _loop == LoopMode.off
                              ? LoopMode.all
                              : _loop == LoopMode.all
                              ? LoopMode.one
                              : LoopMode.off;
                          audioHandler.setLoopMode(next);
                        },
                        icon: Icon(
                          _loop == LoopMode.one ? Icons.repeat_one : Icons.repeat,
                          size: 20,
                          color: _loop == LoopMode.off
                              ? Theme.of(context).colorScheme.outline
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

class DownloadsPage extends StatefulWidget {
  const DownloadsPage({super.key});

  @override
  State<DownloadsPage> createState() => _DownloadsPageState();
}

class _DownloadsPageState extends State<DownloadsPage> {
  List<DownloadItem> _items = [];
  int _used = 0;
  bool _developerMode = false;
  StreamSubscription<DownloadItem>? _sub;

  @override
  void initState() {
    super.initState();
    AppPrefs.developerMode().then((enabled) {
      if (!mounted) return;
      setState(() => _developerMode = enabled);
    });
    _sub = downloadService.changes.stream.listen((_) => _load());
    _load();
  }

  Future<void> _showDiagnostics(DownloadItem item) async {
    final rows = await downloadService.diagnosticsFor(item.id);
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'تشخيص ${surahNameAr(item.surahNumber)}',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              Expanded(
                child: rows.isEmpty
                    ? const Text('لا يوجد سجل لهذه المهمة.')
                    : ListView.builder(
                        itemCount: rows.length,
                        itemBuilder: (context, index) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Text(
                            rows[index].display,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      ),
              ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: () {
                    unawaited(downloadService.clearDiagnostics());
                    Navigator.pop(context);
                  },
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('مسح السجل'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _retryItem(DownloadItem item) async {
    await downloadService.downloadSurah(
      reciterKey: item.reciterKey,
      reciterName: item.reciterName,
      moshafId: item.moshafId,
      surah: item.surahNumber,
      url: item.url,
    );
    await _load();
  }

  Future<void> _load() async {
    final items = await downloadService.database.downloads();
    final used = await downloadService.usedBytes();
    if (!mounted) return;
    setState(() {
      _items = items;
      _used = used;
    });
  }

  @override
  Widget build(BuildContext context) {
    final done = _items.where((i) => i.status == DownloadStatus.done).length;
    return Scaffold(
      appBar: AppBar(title: const Text('التحميلات')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('$done من ${_items.length} سورة'),
                  LinearProgressIndicator(
                    value: _items.isEmpty ? 0 : done / _items.length,
                  ),
                  const SizedBox(height: 8),
                  Text('الحجم المستخدم: ${(_used / 1048576).round()} ميجابايت'),
                ],
              ),
            ),
          ),
          ..._items.map(
            (i) => ListTile(
              leading: i.status == DownloadStatus.done
                  ? const Icon(Icons.check_circle, semanticLabel: '✓')
                  : i.status == DownloadStatus.failed
                  ? Icon(
                      Icons.warning_amber_rounded,
                      color: Theme.of(context).colorScheme.error,
                      semanticLabel: '⚠️',
                    )
                  : i.status == DownloadStatus.downloading
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.cloud_outlined),
              title: Text(
                '${i.reciterName} — ${surahNameAr(i.surahNumber)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LinearProgressIndicator(value: i.progress),
                  if (i.error != null && i.error!.isNotEmpty)
                    Text(
                      i.error!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                ],
              ),
              onTap: _developerMode && i.status == DownloadStatus.failed
                  ? () => _showDiagnostics(i)
                  : null,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (i.status == DownloadStatus.failed)
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 104),
                      child: SizedBox(
                        height: 48,
                        child: TextButton.icon(
                          onPressed: () => _retryItem(i),
                          icon: const Icon(Icons.refresh, size: 18),
                          label: Text(
                            NoorL10n.of(context).surahRetry,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ),
                  PopupMenuButton<String>(
                    onSelected: (action) async {
                      if (action == 'pause') await downloadService.pause(i.id);
                      if (action == 'resume') {
                        await downloadService.resume(i.id);
                      }
                      if (action == 'cancel') {
                        await downloadService.cancel(i.id);
                      }
                      await _load();
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'pause', child: Text('إيقاف مؤقت')),
                      PopupMenuItem(value: 'resume', child: Text('استئناف')),
                      PopupMenuItem(value: 'cancel', child: Text('إلغاء وحذف')),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
