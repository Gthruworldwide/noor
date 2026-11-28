/// قراءة تقدّم المصحف من آخر موضع محفوظ أصلًا، دون تعديل وحدة المصحف أو
/// اختراع عدد الآيات. النسبة مبنية على السور فقط ووصفها صريح.
library;

import '../../core/prefs.dart';
import '../../core/surah_names.dart';

class ReadingProgress {
  const ReadingProgress({
    required this.surah,
    required this.ayah,
    required this.labelAr,
    required this.surahFraction,
  });

  final int surah;
  final int ayah;
  final String labelAr;
  final double surahFraction;
}

class ReadingProgressService {
  const ReadingProgressService();

  static const int surahCount = 114;

  Future<ReadingProgress?> load() async {
    final position = await AppPrefs.lastPosition();
    if (position == null) return null;
    final surah = position.surah;
    final ayah = position.ayah;
    if (surah < 1 || surah > surahCount || ayah < 1) return null;
    return ReadingProgress(
      surah: surah,
      ayah: ayah,
      labelAr: 'آخر موضع: ${surahNameAr(surah)}، آية $ayah',
      surahFraction: (surah - 1) / surahCount,
    );
  }
}
