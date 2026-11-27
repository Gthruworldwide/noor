import '../core/api.dart';
import '../core/arabic.dart';
import '../core/constants.dart';
import '../core/db.dart';
import '../core/models.dart';
import '../core/prefs.dart';

/// جلب المصحف العثماني مرة واحدة، وتخزينه محليًا للقراءة والبحث بدون إنترنت.
class QuranService {
  QuranService({ApiClient? api, AppDatabase? db})
    : _api = api ?? ApiClient(),
      _db = db ?? AppDatabase.instance;

  final ApiClient _api;
  final AppDatabase _db;

  Future<void> ensureCached({
    void Function(double progress)? onProgress,
  }) async {
    if (await _db.isQuranCached() && (await _db.surahs()).length == 114) return;

    final data = await _api.getJson(
      '${AppConstants.quranCloudBase}/quran/quran-uthmani',
    ) as Map<String, dynamic>;
    final list = (data['data'] as List<dynamic>? ?? []);
    if (list.length != 114) {
      throw StateError('الاستجابة لا تحتوي على 114 سورة');
    }

    final surahs = <Surah>[];
    final ayahs = <Ayah>[];
    for (var i = 0; i < list.length; i++) {
      final s = list[i] as Map<String, dynamic>;
      surahs.add(Surah.fromJson(s));
      for (final a in (s['ayahs'] as List<dynamic>? ?? [])) {
        final am = a as Map<String, dynamic>;
        final text = am['text'] as String? ?? '';
        ayahs.add(Ayah.fromJson(am, normalized: ArabicText.normalize(text)));
      }
      onProgress?.call((i + 1) / 114);
    }
    await _db.saveQuran(surahs, ayahs);
  }

  Future<List<Surah>> surahs() => _db.surahs();

  Future<List<Ayah>> ayahs(int surahNumber) => _db.ayahsOf(surahNumber);

  Future<void> saveLastPosition(int surah, int ayah) =>
      AppPrefs.saveLastPosition(surah, ayah);
}
