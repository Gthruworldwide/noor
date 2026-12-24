import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// إعدادات خفيفة غير حسّاسة. لا تُخزَّن هنا أي أسرار أو مفاتيح API.
class AppPrefs {
  AppPrefs._();
  static SharedPreferences? _instance;

  static Future<SharedPreferences> get instance async =>
      _instance ??= await SharedPreferences.getInstance();

  static const _dark = 'dark_mode';
  static const _wifiOnly = 'wifi_only';
  static const _fontSize = 'quran_font_size';
  static const _lastSurah = 'last_surah';
  static const _lastAyah = 'last_ayah';
  static const _lastPosUpdatedAt = 'last_pos_updated_at';
  static const _athkarFavorites = 'athkar_favorites';
  static const _hifzRanges = 'hifz_ranges';
  static const _lastReciter = 'last_reciter_key';
  static const _lastMoshaf = 'last_moshaf_id';
  static const _notifPrefix = 'notif_';
  static const _lastLat = 'last_lat';
  static const _lastLng = 'last_lng';
  static const _asrSchool = 'asr_school';
  static const _prayerOffsets = 'prayer_offsets';
  static const _astroNotifyPrefix = 'astro_notify_';
  static const _astronomyArabicDigits = 'astronomy_arabic_digits';
  static const _developerMode = 'developer_mode';
  static const _appLocale = 'app_locale';
  static const _radioDataSaver = 'radio_data_saver';
  static const _lastUpdateCheckAt = 'update_last_check_at';
  static const _dailyNotifyPrefix = 'daily_notify_';
  static const _dailyNotifyTime = 'daily_notify_time';

  /// الفئات الأربع للإشعار اليومي الموحّد. الافتراض مغلق احترامًا للخصوصية.
  static const List<String> dailyNotificationCategories = [
    'religious',
    'astronomical',
    'historical',
    'scientific',
  ];

  static Future<bool> dailyNotificationEnabled(String key) async =>
      (await instance).getBool('$_dailyNotifyPrefix$key') ?? false;
  static Future<void> setDailyNotificationEnabled(
    String key,
    bool value,
  ) async => (await instance).setBool('$_dailyNotifyPrefix$key', value);

  /// وقت الإشعار اليومي المحلي (HH:mm)، الافتراض 07:00.
  static Future<String> dailyNotificationTime() async =>
      (await instance).getString(_dailyNotifyTime) ?? '07:00';
  static Future<void> setDailyNotificationTime(String value) async {
    final normalized = normalizeDailyNotificationTime(value);
    await (await instance).setString(_dailyNotifyTime, normalized);
  }

  static String normalizeDailyNotificationTime(String value) {
    final match = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(value.trim());
    if (match == null) return '07:00';
    final hour = int.tryParse(match.group(1)!);
    final minute = int.tryParse(match.group(2)!);
    if (hour == null || minute == null) return '07:00';
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return '07:00';
    return '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
  }

  static ({int hour, int minute}) parseDailyNotificationTime(String value) {
    final normalized = normalizeDailyNotificationTime(value);
    final parts = normalized.split(':');
    return (hour: int.parse(parts[0]), minute: int.parse(parts[1]));
  }

  /// إشعارات الفلك اختيارية وافتراضها مغلق؛ لا تُطلب أذونات إشعارات جديدة هنا.
  static const List<String> astroNotificationCategories = [
    'visible',
    'meteor',
    'eclipse',
    'conjunction',
    'opportunity',
  ];

  static Future<bool> astroNotificationEnabled(String key) async =>
      (await instance).getBool('$_astroNotifyPrefix$key') ?? false;
  static Future<void> setAstroNotificationEnabled(
    String key,
    bool value,
  ) async => (await instance).setBool('$_astroNotifyPrefix$key', value);

  static Future<bool> darkMode() async =>
      (await instance).getBool(_dark) ?? false;
  static Future<void> setDarkMode(bool v) async =>
      (await instance).setBool(_dark, v);

  static Future<bool> wifiOnly() async =>
      (await instance).getBool(_wifiOnly) ?? true;
  static Future<void> setWifiOnly(bool v) async =>
      (await instance).setBool(_wifiOnly, v);

  /// وضع توفير بيانات البث المباشر مفعّل افتراضيًا.
  /// يختار البث المنخفض عند توفره، ويُغلق تدفق الصوت عند الإيقاف المؤقت.
  static Future<bool> radioDataSaver() async =>
      (await instance).getBool(_radioDataSaver) ?? true;
  static Future<void> setRadioDataSaver(bool v) async =>
      (await instance).setBool(_radioDataSaver, v);

  /// توقيت آخر فحص لتحديثات التطبيق بالمللي ثانية (لحد مرة كل 12 ساعة).
  static Future<int?> lastUpdateCheckAt() async =>
      (await instance).getInt(_lastUpdateCheckAt);
  static Future<void> setLastUpdateCheckAt(int milliseconds) async =>
      (await instance).setInt(_lastUpdateCheckAt, milliseconds);

  static Future<double> quranFontSize() async =>
      (await instance).getDouble(_fontSize) ?? 26;
  static Future<void> setQuranFontSize(double v) async =>
      (await instance).setDouble(_fontSize, v);

  static Future<void> saveLastPosition(
    int surah,
    int ayah, {
    int? updatedAtMs,
  }) async {
    final p = await instance;
    final ts = updatedAtMs ?? DateTime.now().millisecondsSinceEpoch;
    await p.setInt(_lastSurah, surah);
    await p.setInt(_lastAyah, ayah);
    await p.setInt(_lastPosUpdatedAt, ts);
  }

  static Future<int> khatmahUpdatedAt() async =>
      (await instance).getInt(_lastPosUpdatedAt) ?? 0;

  static Future<({int surah, int ayah})?> lastPosition() async {
    final p = await instance;
    final s = p.getInt(_lastSurah);
    final a = p.getInt(_lastAyah);
    if (s == null || a == null) return null;
    return (surah: s, ayah: a);
  }

  static Future<({double lat, double lng})?> lastLocation() async {
    final p = await instance;
    final lat = p.getDouble(_lastLat);
    final lng = p.getDouble(_lastLng);
    if (lat == null || lng == null) return null;
    return (lat: lat, lng: lng);
  }

  static Future<void> saveLocation(double lat, double lng) async {
    final p = await instance;
    await p.setDouble(_lastLat, lat);
    await p.setDouble(_lastLng, lng);
  }

  static Future<String?> lastReciter() async =>
      (await instance).getString(_lastReciter);
  static Future<void> setLastReciter(String key) async =>
      (await instance).setString(_lastReciter, key);

  static Future<int?> lastMoshaf() async =>
      (await instance).getInt(_lastMoshaf);
  static Future<void> setLastMoshaf(int id) async =>
      (await instance).setInt(_lastMoshaf, id);

  static const _lastRecitation = 'last_recitation_surah';
  static const _audioSource = 'audio_last_source';
  static const _audioRadioId = 'audio_last_radio_id';
  static const _audioPositionMs = 'audio_last_position_ms';
  static const _audioSpeed = 'audio_last_speed';
  static const _audioLoop = 'audio_last_loop';

  /// آخر سورة تلاوة بدأ تشغيلها (لعرض «متابعة الاستماع» في الرئيسية).
  static Future<int?> lastRecitation() async =>
      (await instance).getInt(_lastRecitation);
  static Future<void> setLastRecitation(int surah) async =>
      (await instance).setInt(_lastRecitation, surah);

  /// حالة المشغّل تُحفظ للاستعادة بدون تشغيل تلقائي.
  static Future<String> audioLastSource() async =>
      (await instance).getString(_audioSource) ?? 'recitation';
  static Future<void> setAudioLastSource(String value) async =>
      (await instance).setString(_audioSource, value);

  static Future<String?> audioLastRadioId() async =>
      (await instance).getString(_audioRadioId);
  static Future<void> setAudioLastRadioId(String? value) async {
    final p = await instance;
    if (value == null || value.isEmpty) {
      await p.remove(_audioRadioId);
    } else {
      await p.setString(_audioRadioId, value);
    }
  }

  static Future<int> audioLastPositionMs() async =>
      (await instance).getInt(_audioPositionMs) ?? 0;
  static Future<void> setAudioLastPositionMs(int value) async =>
      (await instance).setInt(_audioPositionMs, value < 0 ? 0 : value);

  static Future<double> audioLastSpeed() async =>
      (await instance).getDouble(_audioSpeed) ?? 1.0;
  static Future<void> setAudioLastSpeed(double value) async =>
      (await instance).setDouble(_audioSpeed, value);

  static Future<String> audioLastLoop() async =>
      (await instance).getString(_audioLoop) ?? 'off';
  static Future<void> setAudioLastLoop(String value) async =>
      (await instance).setString(_audioLoop, value);

  static Future<bool> notificationEnabled(String prayerKey) async =>
      (await instance).getBool('$_notifPrefix$prayerKey') ?? true;
  static Future<void> setNotificationEnabled(
    String prayerKey,
    bool value,
  ) async => (await instance).setBool('$_notifPrefix$prayerKey', value);

  /// مذهب العصر: 'shafi' (الافتراضي) أو 'hanafi'.
  static Future<String> asrSchool() async =>
      (await instance).getString(_asrSchool) ?? 'shafi';
  static Future<void> setAsrSchool(String school) async => (await instance)
      .setString(_asrSchool, school == 'hanafi' ? 'hanafi' : 'shafi');

  /// تعديلات بالدقائق لكل صلاة/شروق. تُستخدم للعرض والإشعارات معًا.
  static Future<Map<String, int>> prayerOffsets() async {
    final raw = (await instance).getString(_prayerOffsets);
    if (raw == null || raw.isEmpty) return const {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return {
        for (final entry in decoded.entries)
          entry.key: (entry.value as num).round(),
      };
    } catch (_) {
      return const {};
    }
  }

  static Future<void> setPrayerOffsets(Map<String, int> offsets) async {
    final clean = <String, int>{
      for (final entry in offsets.entries)
        if (entry.value.abs() <= 60) entry.key: entry.value,
    };
    await (await instance).setString(_prayerOffsets, jsonEncode(clean));
  }

  /// الأرقام الهندية العربية هي الافتراض في شاشات الفلك؛ يمكن تغييرها هنا.
  static Future<bool> astronomyArabicDigits() async =>
      (await instance).getBool(_astronomyArabicDigits) ?? true;
  static Future<void> setAstronomyArabicDigits(bool value) async =>
      (await instance).setBool(_astronomyArabicDigits, value);

  /// وضع المطوّر يُفعّل بسبع ضغطات على رقم الإصدار في «عن التطبيق».
  /// لا يغيّر أي سلوك للمستخدم العادي، ويسمح بعرض سجل التنزيل المفصّل.
  static Future<bool> developerMode() async =>
      (await instance).getBool(_developerMode) ?? false;
  static Future<void> setDeveloperMode(bool value) async =>
      (await instance).setBool(_developerMode, value);

  /// لغة واجهة المستخدم المختارة: 'ar' (الافتراضية، اتجاه RTL) أو 'en' (اتجاه LTR).
  static Future<String> appLocale() async =>
      (await instance).getString(_appLocale) ?? 'ar';
  static Future<void> setAppLocale(String code) async {
    if (code != 'ar' && code != 'en') return;
    await (await instance).setString(_appLocale, code);
  }

  static const _athkarDate = 'athkar_progress_date';
  static const _athkarCounts = 'athkar_progress_counts';

  static String _todayKey() {
    final now = DateTime.now();
    return '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
  }

  /// تقدّم الأذكار اليومي. يُصفَّر تلقائيًا عند تغيّر تاريخ الجهاز.
  static Future<Map<String, int>> athkarProgress() async {
    final p = await instance;
    final today = _todayKey();
    if (p.getString(_athkarDate) != today) {
      await p.remove(_athkarCounts);
      await p.setString(_athkarDate, today);
      return const {};
    }
    final raw = p.getString(_athkarCounts);
    if (raw == null || raw.isEmpty) return const {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return {
        for (final entry in decoded.entries)
          entry.key: (entry.value as num).round(),
      };
    } catch (_) {
      return const {};
    }
  }

  static Future<void> saveAthkarProgress(Map<String, int> counts) async {
    final p = await instance;
    await p.setString(_athkarDate, _todayKey());
    await p.setString(_athkarCounts, jsonEncode(counts));
  }

  static Future<void> resetAthkarProgress() async {
    final p = await instance;
    await p.remove(_athkarCounts);
    await p.setString(_athkarDate, _todayKey());
  }

  static Future<List<String>> athkarFavorites() async {
    final raw = (await instance).getStringList(_athkarFavorites);
    return raw ?? const <String>[];
  }

  static Future<void> setAthkarFavorites(List<String> ids) async {
    final clean = ids.where((e) => e.trim().isNotEmpty).toSet().toList()
      ..sort();
    await (await instance).setStringList(_athkarFavorites, clean);
  }

  static Future<List<Map<String, dynamic>>> hifzRanges() async {
    final raw = (await instance).getString(_hifzRanges);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  static Future<void> setHifzRanges(List<Map<String, dynamic>> ranges) async {
    await (await instance).setString(_hifzRanges, jsonEncode(ranges));
  }

  static const _recentSearches = 'recent_search_queries';
  static const int _maxRecentSearches = 5;

  /// استرجاع آخر 5 عمليات بحث محفوظة.
  static Future<List<String>> recentSearches() async {
    final list =
        (await instance).getStringList(_recentSearches) ?? const <String>[];
    return list.take(_maxRecentSearches).toList(growable: false);
  }

  /// إضافة استعلام جديد في مقدمة السجل مع منع التكرار والالتزام بحد 5 عناصر.
  static Future<List<String>> addRecentSearch(String rawQuery) async {
    final cleaned = rawQuery.trim();
    if (cleaned.length < 2) return recentSearches();

    final prefs = await instance;
    final current = List<String>.from(
      prefs.getStringList(_recentSearches) ?? const <String>[],
    );

    // إزالة التكرار إن وُجد لإعادة رفعه إلى المقدمة.
    current.removeWhere((item) => item == cleaned);
    current.insert(0, cleaned);

    if (current.length > _maxRecentSearches) {
      current.removeRange(_maxRecentSearches, current.length);
    }

    await prefs.setStringList(_recentSearches, current);
    return List.unmodifiable(current);
  }

  /// مسح سجل البحث بالكامل.
  static Future<void> clearRecentSearches() async {
    await (await instance).remove(_recentSearches);
  }
}
