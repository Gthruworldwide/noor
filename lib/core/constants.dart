/// ثوابت مركزية لكل التطبيق. لا تكرّر الروابط أو أسماء النماذج في ملفات أخرى.
library;

class AppConstants {
  static const appName = 'نور';
  static const appTagline = 'رفيقك اليومي في الصلاة والقرآن والسنة';

  // الكعبة المشرفة
  static const kaabaLatitude = 21.4225;
  static const kaabaLongitude = 39.8262;

  /// موقع احتياطي مُعلَّم بوضوح عندما يرفض المستخدم الإذن أو يتعذّر تحديده.
  static const cairoLatitude = 30.0444;
  static const cairoLongitude = 31.2357;

  /// احتياطي سطح المكتب: القاهرة/6 أكتوبر عند تعذّر GPS.
  static const fallbackLatitude = 30.0444;
  static const fallbackLongitude = 31.2357;

  // مصادر البيانات (جميعها مجانية بدون مفاتيح)
  static const quranCloudBase = 'https://api.alquran.cloud/v1';
  static const aladhanBase = 'https://api.aladhan.com/v1';
  static const mp3QuranReciters =
      'https://www.mp3quran.net/api/v3/reciters?language=ar';

  /// تُعرض من التطبيق تحت كل نتيجة فلكية، ولا يكتبها أي نموذج.
  static const astronomyDisclaimer = 'معلومات فلكية تعليمية، وليست تنبؤًا';

  static const int totalSurahs = 114;
  static const int searchPageSize = 20;
  static const int maxDownloadRetries = 3;
}

/// نعرف القارئ بالاسم لا بالـ ID (كما طُلب). الـ IDs تتغير؛ الأسماء أثبت.
/// كل التوكنات يجب أن توجد في اسم القارئ الذي يُرجعه API.
class ReciterSeed {
  final String key;
  final String displayName;
  final List<String> nameTokens;

  const ReciterSeed(this.key, this.displayName, this.nameTokens);

  bool matches(String apiName) {
    final n = apiName.replaceAll(RegExp(r'\s+'), '');
    return nameTokens.every(
      (t) => n.contains(t.replaceAll(RegExp(r'\s+'), '')),
    );
  }
}

const List<ReciterSeed> kReciterSeeds = [
  ReciterSeed('husary', 'محمود خليل الحصري', ['الحصري']),
  ReciterSeed('munshawi', 'محمد صديق المنشاوي', ['المنشاوي']),
  ReciterSeed('abdulbasit', 'عبد الباسط عبد الصمد', ['باسط']),
  ReciterSeed('mustafaismail', 'مصطفى إسماعيل', ['مصطفى', 'إسماعيل']),
  ReciterSeed('banna', 'محمود علي البنا', ['البنا']),
];

const Map<String, String> kPrayerNamesAr = {
  'fajr': 'الفجر',
  'sunrise': 'الشروق',
  'dhuhr': 'الظهر',
  'asr': 'العصر',
  'maghrib': 'المغرب',
  'isha': 'العشاء',
};

/// أسماء الصلاة للواجهة الإنجليزية (علامات contenido; نص القرآن والحديث unaffected).
const Map<String, String> kPrayerNamesEn = {
  'fajr': 'Fajr',
  'sunrise': 'Sunrise',
  'dhuhr': 'Dhuhr',
  'asr': 'Asr',
  'maghrib': 'Maghrib',
  'isha': 'Isha',
};

/// لا يُعرض "الشروق" كصلاة في العدّاد، فقط في القائمة.
const List<String> kPrayerOrder = [
  'fajr',
  'sunrise',
  'dhuhr',
  'asr',
  'maghrib',
  'isha',
];

const List<String> kActualPrayers = ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'];
