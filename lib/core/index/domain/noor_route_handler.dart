/// موجّه تنقل `noor://` فعلي للفهرس الشامل (المرحلة الأولى).
///
/// روابط مستقرة: `noor://quran:<surah>`, `noor://quran:<surah>:<ayah>`,
/// `noor://hadith`, `noor://hadith:<collection>`, `noor://athkar:<category>`,
/// `noor://astronomy`, `noor://event:<id>`, `noor://settings`, `noor://index`,
/// `noor://prayer`, `noor://audio`, `noor://about`, `noor://sources`.
/// لا `debugPrint`. يفتح الشاشة/السورة/القسم.
library;

import 'package:material_ui/material_ui.dart';

import '../../../astronomy/presentation/astronomy_hub_screen.dart';
import '../../../core/di.dart';
import '../../../features/audio/audio_screen.dart';
import '../../../features/hadith/hadith_screen.dart';
import '../../../features/prayer/prayer_screen.dart';
import '../../../features/quran/quran_screen.dart';
import '../../../features/settings/about_screen.dart';
import '../../../features/settings/settings_screen.dart';
import '../../../features/settings/sources_screen.dart';
import '../../../features/athkar/athkar_screen.dart';
import '../presentation/global_index_screen.dart';

/// يحلّ رابط `noor://` إلى Widget ويفتحه.
class NoorRouteHandler {
  const NoorRouteHandler._();

  static const String scheme = 'noor';
  static const String _prefix = 'noor://';

  /// يزيل `noor://` ويعيد الجسم `kind:payload`.
  static String normalizeTarget(String target) {
    var t = target.trim();
    if (t.startsWith(_prefix)) {
      t = t.substring(_prefix.length);
    } else if (t.startsWith('$scheme:')) {
      t = t.substring('$scheme:'.length);
    }
    return t;
  }

  /// يبني الشاشة المستهدفة أو `null` إن لم يُعرَف المسار.
  static Widget? resolve(String target) {
    final body = normalizeTarget(target);
    if (body.isEmpty) return null;
    final parts = body.split(':');
    final kind = parts[0];
    switch (kind) {
      case 'quran':
        // noor://quran → قائمة السور؛ noor://quran:N → فتح سورة؛
        // noor://quran:N:A → فتح سورة عند آية.
        if (parts.length >= 2) {
          final surah = int.tryParse(parts[1]);
          if (surah != null && surah >= 1 && surah <= 114) {
            final ayah = parts.length >= 3 ? int.tryParse(parts[2]) : null;
            return SurahReaderPage(surahNumber: surah, jumpToAyah: ayah);
          }
        }
        return const QuranScreen();
      case 'hadith':
        return const HadithScreen();
      case 'athkar':
        return AthkarScreen(
          initialCategoryId: parts.length >= 2 ? parts[1] : null,
        );
      case 'astronomy':
      case 'event':
        return _astronomy();
      case 'settings':
        return const SettingsScreen();
      case 'index':
        return const GlobalIndexScreen();
      case 'prayer':
        return const PrayerScreen();
      case 'audio':
        return const AudioScreen();
      case 'about':
        return const AboutScreen();
      case 'sources':
        return const AppSourcesScreen();
      case 'screen':
        // noor://screen:<name> → إعادة توجيه لنفس المعالج بالاسم.
        if (parts.length >= 2) return resolve(parts[1]);
        return null;
      default:
        return null;
    }
  }

  static Widget _astronomy() => AstronomyHubScreen(
    repository: astronomyRepository,
    scheduler: astronomyNotificationScheduler,
  );

  /// يفتح الشاشة عبر `Navigator`. يعيد `true` إن تم التنقل.
  static Future<bool> open(BuildContext context, String target) async {
    final route = resolve(target);
    if (route == null) return false;
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => route));
    return true;
  }
}
