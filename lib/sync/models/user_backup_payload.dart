import 'dart:convert';

/// إصدار بنية النسخة الاحتياطية الحالي.
const int kBackupSchemaVersion = 1;

/// نموذج payload JSON خفيف للنسخة الاحتياطية المحلية.
/// يضم تفضيلات التطبيق، إعدادات التذكيرات، آخر موضع قراءة، والمفضلة،
/// وسجل السور المحمّلة سابقاً. لا يتضمن أي ملفات صوتية.
class UserBackupPayload {
  /// إصدار بنية النسخة الاحتياطية؛ للتحقق من السلامة ورفض الإصدارات الأحدث.
  final int schemaVersion;

  /// تفضيلات العرض
  final bool isDarkMode;
  final String selectedFontSize; // حجم الخط المحفوظ
  final String selectedCity; // المدينة أو الإحداثيات المحفوظة
  final String selectedCalculationMethod; // طريقة حساب التوقيت

  /// لغة الواجهة 'ar'/'en'.
  final String appLocale;

  /// إعدادات الهوية/الاكتشاف + الملخص اليومي (`NoorIdentity.toJson`، بما فيها `digest`).
  final Map<String, dynamic> identity;

  /// إعدادات التذكيرات الإيمانية
  final List<String>
  reminderTimes; // مواقيت التذكيرات (مثلاً: ['05:00', '13:00', '18:00'])
  final bool remindersEnabled;

  /// آخر موضع قراءة في المصحف
  final int lastSurahNumber;
  final int lastAyahNumber;
  final String lastReadAt; // ISO 8601 timestamp

  /// المفضلة (سور مفخرة)
  final List<int> favoriteSurahNumbers;

  /// سجل السور المحمّلة previously
  /// Keys: reciterKey, moshafId, surahNumbers (`List<int>`)
  final Map<String, dynamic> downloadedSurahs; // e.g. {'hafsa': {'moshafId': '123', 'surahNumbers': [1,2,3]}}

  const UserBackupPayload({
    this.schemaVersion = kBackupSchemaVersion,
    this.isDarkMode = false,
    this.selectedFontSize = 'medium',
    this.selectedCity = '',
    this.selectedCalculationMethod = 'egyptian',
    this.appLocale = 'ar',
    this.identity = const {},
    this.reminderTimes = const [],
    this.remindersEnabled = true,
    this.lastSurahNumber = 1,
    this.lastAyahNumber = 1,
    this.lastReadAt = '',
    this.favoriteSurahNumbers = const [],
    this.downloadedSurahs = const {},
  });

  /// تحويل إلى Map للسلسلة JSON
  Map<String, dynamic> toMap() => {
    'schemaVersion': schemaVersion,
    'isDarkMode': isDarkMode,
    'selectedFontSize': selectedFontSize,
    'selectedCity': selectedCity,
    'selectedCalculationMethod': selectedCalculationMethod,
    'appLocale': appLocale,
    'identity': identity,
    'reminderTimes': reminderTimes,
    'remindersEnabled': remindersEnabled,
    'lastSurahNumber': lastSurahNumber,
    'lastAyahNumber': lastAyahNumber,
    'lastReadAt': lastReadAt,
    'favoriteSurahNumbers': favoriteSurahNumbers,
    'downloadedSurahs': downloadedSurahs,
  };

  /// من Map إلى UserBackupPayload
  factory UserBackupPayload.fromMap(Map<String, dynamic> map) =>
      UserBackupPayload(
        schemaVersion:
            (map['schemaVersion'] as num?)?.toInt() ?? kBackupSchemaVersion,
        isDarkMode: map['isDarkMode'] as bool? ?? false,
        selectedFontSize: map['selectedFontSize'] as String? ?? 'medium',
        selectedCity: map['selectedCity'] as String? ?? '',
        selectedCalculationMethod:
            map['selectedCalculationMethod'] as String? ?? 'egyptian',
        appLocale: map['appLocale'] as String? ?? 'ar',
        identity: (map['identity'] is Map)
            ? Map<String, dynamic>.from(map['identity'] as Map)
            : const {},
        reminderTimes: List<String>.from(map['reminderTimes'] ?? []),
        remindersEnabled: map['remindersEnabled'] as bool? ?? true,
        lastSurahNumber: (map['lastSurahNumber'] as num?)?.toInt() ?? 1,
        lastAyahNumber: (map['lastAyahNumber'] as num?)?.toInt() ?? 1,
        lastReadAt: map['lastReadAt'] as String? ?? '',
        favoriteSurahNumbers: List<int>.from(map['favoriteSurahNumbers'] ?? []),
        downloadedSurahs:
            map['downloadedSurahs'] as Map<String, dynamic>? ?? {},
      );

  ///serialize to JSON string
  String toJson() => jsonEncode(toMap());

  /// deserialize from JSON string
  factory UserBackupPayload.fromJson(String source) =>
      UserBackupPayload.fromMap(jsonDecode(source) as Map<String, dynamic>);

  /// إنشاء نسخة مشتقة من هذا الكائن بتعديل الحقول المحددة فقط.
  UserBackupPayload copyWith({
    int? schemaVersion,
    bool? isDarkMode,
    String? selectedFontSize,
    String? selectedCity,
    String? selectedCalculationMethod,
    String? appLocale,
    Map<String, dynamic>? identity,
    List<String>? reminderTimes,
    bool? remindersEnabled,
    int? lastSurahNumber,
    int? lastAyahNumber,
    String? lastReadAt,
    List<int>? favoriteSurahNumbers,
    Map<String, dynamic>? downloadedSurahs,
  }) {
    return UserBackupPayload(
      schemaVersion: schemaVersion ?? this.schemaVersion,
      isDarkMode: isDarkMode ?? this.isDarkMode,
      selectedFontSize: selectedFontSize ?? this.selectedFontSize,
      selectedCity: selectedCity ?? this.selectedCity,
      selectedCalculationMethod:
          selectedCalculationMethod ?? this.selectedCalculationMethod,
      appLocale: appLocale ?? this.appLocale,
      identity: identity ?? this.identity,
      reminderTimes: reminderTimes ?? this.reminderTimes,
      remindersEnabled: remindersEnabled ?? this.remindersEnabled,
      lastSurahNumber: lastSurahNumber ?? this.lastSurahNumber,
      lastAyahNumber: lastAyahNumber ?? this.lastAyahNumber,
      lastReadAt: lastReadAt ?? this.lastReadAt,
      favoriteSurahNumbers: favoriteSurahNumbers ?? this.favoriteSurahNumbers,
      downloadedSurahs: downloadedSurahs ?? this.downloadedSurahs,
    );
  }
}
