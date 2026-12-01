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

  // مصادر البيانات (كلها مجانية بدون مفاتيح، عدا مزوّدي الذكاء الاصطناعي عبر Worker)
  static const quranCloudBase = 'https://api.alquran.cloud/v1';
  static const aladhanBase = 'https://api.aladhan.com/v1';
  static const mp3QuranReciters =
      'https://www.mp3quran.net/api/v3/reciters?language=ar';
  static const hadithBase =
      'https://cdn.jsdelivr.net/gh/fawazahmed0/hadith-api@1';

  /// العنوان العام للخدمة الوسيطة (Cloudflare Worker). لا يوجد أي مفتاح API
  /// داخل التطبيق؛ مفاتيح المزوّدين وترويسات المصادقة على الخادم فقط.
  /// يُضبط عند البناء: --dart-define=NOOR_AI_ENDPOINT=https://YOUR-WORKER/ask
  /// ويمكن للمستخدم تغييره لاحقًا من الإعدادات (قيمة غير حساسة).
  static const aiEndpoint = String.fromEnvironment('NOOR_AI_ENDPOINT');

  /// اسم الطراز مُثبَّت عن قصد ويُستخدم في مساري Worker وFirebase فقط؛
  /// لا يختاره المستخدم ولا يُرسل أي مفتاح من التطبيق. القيم الفعلية للـ Worker
  /// في server/cloudflare-worker/src/env.ts وwrangler.toml.
  static const aiModel = 'gemini-3.5-flash-lite';

  /// المزوّد الافتراضي هو Worker. لا يُفعّل مسار Firebase إلا بعد تحقّق
  /// جهازي حقيقي، عبر --dart-define=NOOR_AI_PROVIDER=firebase.
  static const aiProvider = String.fromEnvironment(
    'NOOR_AI_PROVIDER',
    defaultValue: 'worker',
  );

  /// مهلة بسيطة محلية تمنع الضغط المتكرر على زر الإرسال أو البحث بالمعنى.
  static const aiCooldown = Duration(seconds: 3);

  static bool get useFirebaseAi =>
      aiProvider.trim().toLowerCase() == 'firebase';

  /// إشعار الخصوصية الثابت في الإعدادات و«عن التطبيق».
  static const aiPrivacyNotice =
      'أسئلتك في ميزة الذكاء الاصطناعي تُرسل إلى مزوّد خارجي (Google أو Cloudflare) لمعالجتها';

  /// تُعرض دائمًا مع كل إجابة، حتى لو تعذّر وصول الخادم الوسيط.
  static const askDisclaimer =
      'هذه معلومات عامة وليست فتوى، وللحالات الخاصة راجع دار الإفتاء المصرية أو عالمًا مؤهلًا.';

  /// تُعرض من التطبيق تحت كل نتيجة فلكية، ولا يكتبها النموذج.
  static const astronomyDisclaimer = 'معلومات فلكية تعليمية، وليست تنبؤًا';

  static const int totalSurahs = 114;
  static const int searchPageSize = 20;
  static const int maxDownloadRetries = 3;
}

/// تعريف ثابت لكتب الأحاديث. يُتحقَّق من اسم الإصدار فعليًا عبر editions.json
/// قبل الاستخدام، حتى لا نعتمد على أسماء متخيّلة.
class HadithBookDef {
  final String key;
  final String arabicName;
  final String edition; // مثال: ara-bukhari
  final String sourceName; // الاسم كما يظهر في metadata.name

  const HadithBookDef(this.key, this.arabicName, this.edition, this.sourceName);

  String get url => '${AppConstants.hadithBase}/editions/$edition.min.json';
}

const List<HadithBookDef> kHadithBooks = [
  HadithBookDef('bukhari', 'صحيح البخاري', 'ara-bukhari', 'Sahih Bukhari'),
  HadithBookDef('muslim', 'صحيح مسلم', 'ara-muslim', 'Sahih Muslim'),
  HadithBookDef('abudawud', 'سنن أبي داود', 'ara-abudawud', 'Sunan Abu Dawud'),
  HadithBookDef('tirmidhi', 'جامع الترمذي', 'ara-tirmidhi', 'Jami At Tirmidhi'),
  HadithBookDef('nasai', 'سنن النسائي', 'ara-nasai', 'Sunan an Nasai'),
  HadithBookDef('ibnmajah', 'سنن ابن ماجه', 'ara-ibnmajah', 'Sunan Ibn Majah'),
  HadithBookDef('malik', 'موطأ مالك', 'ara-malik', 'Muwatta Malik'),
  HadithBookDef(
    'nawawi',
    'الأربعون النووية',
    'ara-nawawi',
    'Forty Hadith of an-Nawawi',
  ),
  HadithBookDef('qudsi', 'الأحاديث القدسية', 'ara-qudsi', 'Forty Hadith Qudsi'),
];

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

/// Prayer names for English UI (content labels; raw Quran/Hadith text unaffected).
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
