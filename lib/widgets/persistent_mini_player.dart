import 'package:audio_service/audio_service.dart';
import 'package:material_ui/material_ui.dart';

import '../core/di.dart';
import '../core/navigation/noor_link_bus.dart';
import 'audio_artwork_card.dart';

/// رقم السورة من معرّف المقطع الحالي، أو null للبث المباشر.
///
/// المعرّفات: `{reciterKey}_{surah}` للتلاوات، و`hifz_{surah}_{ayah}_{i}`
/// للحفظ، و`radio_*` للإذاعات.
int? surahOfMediaItem(MediaItem? item) {
  final id = item?.id;
  if (id == null || id.isEmpty || id.startsWith('radio_')) return null;
  if (id.startsWith('hifz_')) {
    final parts = id.split('_');
    return parts.length >= 2 ? int.tryParse(parts[1]) : null;
  }
  final last = id.split('_').last;
  return int.tryParse(last);
}

/// مشغّل مصغّر عصري فوق شريط التبويبات، يظهر عند وجود تلاوة أو بث نشط.
/// يحتوي على غلاف مصغّر وشريط تقدّم رفيع في الأعلى وأزرار تشغيل/تالٍ.
class PersistentMiniPlayer extends StatelessWidget {
  const PersistentMiniPlayer({super.key, required this.onOpenAudioTab});

  /// فتح تبويب الصوتيات (المشغّل الآن) عند لمس البطاقة.
  final VoidCallback onOpenAudioTab;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<MediaItem?>(
      stream: audioHandler.mediaItem,
      builder: (context, itemSnapshot) {
        final item = itemSnapshot.data;
        if (item == null) return const SizedBox.shrink();
        return StreamBuilder<PlaybackState>(
          stream: audioHandler.playbackState,
          builder: (context, stateSnapshot) {
            final state = stateSnapshot.data;
            final playing = state?.playing ?? false;
            return StreamBuilder<Duration>(
              stream: audioHandler.positionStream,
              builder: (context, posSnapshot) {
                final position =
                    posSnapshot.data ?? state?.updatePosition ?? Duration.zero;
                return StreamBuilder<Duration?>(
                  stream: audioHandler.durationStream,
                  builder: (context, durSnapshot) {
                    final duration = durSnapshot.data ?? item.duration;
                    return _MiniPlayerBody(
                      item: item,
                      playing: playing,
                      position: position,
                      duration: duration,
                      onOpenAudioTab: onOpenAudioTab,
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
  }
}

class _MiniPlayerBody extends StatelessWidget {
  const _MiniPlayerBody({
    required this.item,
    required this.playing,
    required this.position,
    required this.duration,
    required this.onOpenAudioTab,
  });

  final MediaItem item;
  final bool playing;
  final Duration position;
  final Duration? duration;
  final VoidCallback onOpenAudioTab;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isRadio = item.id.startsWith('radio_');
    final surah = surahOfMediaItem(item);
    final subtitle = isRadio
        ? 'بث مباشر'
        : ((item.artist?.trim().isNotEmpty ?? false) ? item.artist! : 'تلاوة');
    double progress = 0;
    if (!isRadio && duration != null && duration!.inMilliseconds > 0) {
      progress = (position.inMilliseconds / duration!.inMilliseconds)
          .clamp(0.0, 1.0)
          .toDouble();
    } else if (isRadio) {
      progress = 1;
    }

    return Material(
      color: scheme.surfaceContainer,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: scheme.outlineVariant, width: 1),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 3,
              child: LinearProgressIndicator(
                key: const Key('mini-player-progress'),
                value: progress,
                backgroundColor: scheme.surfaceContainerHighest,
                color: isRadio ? scheme.error : scheme.primary,
              ),
            ),
            InkWell(
              key: const Key('mini-player-open'),
              onTap: onOpenAudioTab,
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(12, 6, 6, 6),
                child: Row(
                  children: [
                    AudioArtworkThumbnail(
                      isRadio: isRadio,
                      surahNumber: surah,
                      size: 46,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  item.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              if (playing) ...[
                                const SizedBox(width: 8),
                                AnimatedAudioBars(
                                  playing: playing,
                                  height: 14,
                                  barWidth: 2,
                                  barCount: 4,
                                  color: isRadio
                                      ? scheme.error
                                      : scheme.primary,
                                ),
                              ],
                            ],
                          ),
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (surah != null)
                      IconButton(
                        key: const Key('mini-player-open-quran'),
                        tooltip: 'فتح المصحف',
                        onPressed: () => NoorLinkBus.instance.openQuranAyah(
                          surah,
                          ayahNumber: 1,
                        ),
                        style: IconButton.styleFrom(
                          minimumSize: const Size(48, 48),
                        ),
                        icon: const Icon(Icons.menu_book_outlined, size: 20),
                      ),
                    IconButton.filled(
                      key: const Key('mini-player-play-pause'),
                      tooltip: playing ? 'إيقاف مؤقت' : 'تشغيل',
                      onPressed: () =>
                          playing ? audioHandler.pause() : audioHandler.play(),
                      style: IconButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        fixedSize: const Size(48, 48),
                        padding: EdgeInsets.zero,
                      ),
                      icon: Icon(
                        playing
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        size: 22,
                      ),
                    ),
                    IconButton(
                      key: const Key('mini-player-next'),
                      tooltip: 'التالي',
                      onPressed: isRadio ? null : audioHandler.skipToNext,
                      style: IconButton.styleFrom(
                        minimumSize: const Size(48, 48),
                      ),
                      icon: const Icon(Icons.skip_next_rounded, size: 24),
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
