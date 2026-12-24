import 'dart:convert';

/// إصدار بنية النسخة الاحتياطية الحالي.
const int kBackupSchemaVersion = 1;

/// نموذج payload JSON خفيف للنسخة الاحتياطية المحلية.
/// يضم تفضيلات التطبيق، إعدادات التذكيرات، آخر موضع قراءة، والمفضلة،
/// وسجل السور المحمّلة سابقاً. لا يتضمن أي ملفات صوتية؛ ملفات MP3 نفسها
/// تبقى على جهاز المستخدم ولا تُرمَّز داخل JSON.
class UserBackupPayload {
  /// إصدار بنية النسخة الاحتياطية؛ للتحقق من السلامة ورفض الإصدارات الأحدث.
  final int schemaVersion;

  /// توضيح صريح داخل بيانات النسخة: ملفات الصوت غير مضمّنة في JSON.
  final bool audioFilesIncluded;

  /// تفضيلات العرض
  final bool isDarkMode;
  final String selectedFontSize; // حجم الخط المحفوظ
  final String selectedCity; // المدينة أو الإحداثيات المحفوظة
  final String selectedCalculationMethod; // طريقة حساب التوقيت

  /// لغة الواجهة 'ar'/'en'.
  final String appLocale;

  /// إعدادات التذكيرات الإيمانية
  final List<String> reminderTimes;
  final bool remindersEnabled;

  /// آخر موضع قراءة في المصحف
  final int lastSurahNumber;
  final int lastAyahNumber;
  final String lastReadAt; // ISO 8601 timestamp

  /// المفضلة (سور مفخرة)
  final List<int> favoriteSurahNumbers;

  /// سجل السور المحمّلة
  final Map<String, dynamic> downloadedSurahs;

  const UserBackupPayload({
    this.schemaVersion = kBackupSchemaVersion,
    this.audioFilesIncluded = false,
    this.isDarkMode = false,
    this.selectedFontSize = 'medium',
    this.selectedCity = '',
    this.selectedCalculationMethod = 'egyptian',
    this.appLocale = 'ar',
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
    'audioFilesIncluded': audioFilesIncluded,
    'isDarkMode': isDarkMode,
    'selectedFontSize': selectedFontSize,
    'selectedCity': selectedCity,
    'selectedCalculationMethod': selectedCalculationMethod,
    'appLocale': appLocale,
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
        audioFilesIncluded: map['audioFilesIncluded'] as bool? ?? false,
        isDarkMode: map['isDarkMode'] as bool? ?? false,
        selectedFontSize: map['selectedFontSize'] as String? ?? 'medium',
        selectedCity: map['selectedCity'] as String? ?? '',
        selectedCalculationMethod:
            map['selectedCalculationMethod'] as String? ?? 'egyptian',
        appLocale: map['appLocale'] as String? ?? 'ar',
        reminderTimes: List<String>.from(map['reminderTimes'] ?? []),
        remindersEnabled: map['remindersEnabled'] as bool? ?? true,
        lastSurahNumber: (map['lastSurahNumber'] as num?)?.toInt() ?? 1,
        lastAyahNumber: (map['lastAyahNumber'] as num?)?.toInt() ?? 1,
        lastReadAt: map['lastReadAt'] as String? ?? '',
        favoriteSurahNumbers: List<int>.from(map['favoriteSurahNumbers'] ?? []),
        downloadedSurahs:
            map['downloadedSurahs'] as Map<String, dynamic>? ?? {},
      );

  UserBackupPayload copyWith({
    int? schemaVersion,
    bool? audioFilesIncluded,
    bool? isDarkMode,
    String? selectedFontSize,
    String? selectedCity,
    String? selectedCalculationMethod,
    String? appLocale,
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
      audioFilesIncluded: audioFilesIncluded ?? this.audioFilesIncluded,
      isDarkMode: isDarkMode ?? this.isDarkMode,
      selectedFontSize: selectedFontSize ?? this.selectedFontSize,
      selectedCity: selectedCity ?? this.selectedCity,
      selectedCalculationMethod:
          selectedCalculationMethod ?? this.selectedCalculationMethod,
      appLocale: appLocale ?? this.appLocale,
      reminderTimes: reminderTimes ?? this.reminderTimes,
      remindersEnabled: remindersEnabled ?? this.remindersEnabled,
      lastSurahNumber: lastSurahNumber ?? this.lastSurahNumber,
      lastAyahNumber: lastAyahNumber ?? this.lastAyahNumber,
      lastReadAt: lastReadAt ?? this.lastReadAt,
      favoriteSurahNumbers: favoriteSurahNumbers ?? this.favoriteSurahNumbers,
      downloadedSurahs: downloadedSurahs ?? this.downloadedSurahs,
    );
  }

  /// serialize to JSON string
  String toJson() => jsonEncode(toMap());

  /// deserialize from JSON string
  factory UserBackupPayload.fromJson(String source) =>
      UserBackupPayload.fromMap(jsonDecode(source) as Map<String, dynamic>);
}
