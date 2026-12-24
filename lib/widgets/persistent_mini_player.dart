import 'package:audio_service/audio_service.dart';
import 'package:material_ui/material_ui.dart';

import '../core/di.dart';
import '../core/navigation/noor_link_bus.dart';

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

/// مشغل مصغّر عائم فوق شريط التبويبات، يظهر عند وجود تلاوة أو بث نشط.
class PersistentMiniPlayer extends StatelessWidget {
  const PersistentMiniPlayer({super.key, required this.onOpenAudioTab});

  /// فتح تبويب الصوتيات عند لمس البطاقة.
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
            final isRadio = item.id.startsWith('radio_');
            final surah = surahOfMediaItem(item);
            final theme = Theme.of(context);
            return Material(
              color: theme.colorScheme.surfaceContainerHighest,
              child: InkWell(
                onTap: onOpenAudioTab,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 2, 8, 2),
                  child: Row(
                    children: [
                      IconButton.filledTonal(
                        tooltip: playing ? 'إيقاف مؤقت' : 'تشغيل',
                        onPressed: () => playing
                            ? audioHandler.pause()
                            : audioHandler.play(),
                        icon: Icon(
                          playing ? Icons.pause : Icons.play_arrow,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              item.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall,
                            ),
                            Text(
                              isRadio ? 'بث مباشر' : (item.artist ?? 'تلاوة'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      if (surah != null)
                        IconButton(
                          tooltip: 'فتح المصحف',
                          onPressed: () => NoorLinkBus.instance.openQuranAyah(
                            surah,
                            ayahNumber: 1,
                          ),
                          icon: const Icon(Icons.menu_book_outlined, size: 20),
                        ),
                      IconButton(
                        tooltip: 'التالي',
                        onPressed: audioHandler.skipToNext,
                        icon: const Icon(Icons.skip_next, size: 22),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
