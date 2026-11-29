import 'dart:convert';

/// نموذجpayload JSON خفيف للنسخة الاحتياطيةlocal.
/// يضم تفضيلات التطبيق، إعدادات التذكيرات، آخر موضع قراءة، والمفضلة،
/// وسجل السور المحمّلة سابقاً. لا يتضمن أي ملفات صوتية.
class UserBackupPayload {
  /// تفضيلات العرض
  final bool isDarkMode;
  final String selectedFontSize; // 'small' | 'medium' | 'large' | 'xl'
  final String selectedCity; // المدينة أو الإحداثيات المحفوظة
  final String selectedCalculationMethod; // طريقة حساب التوقيت

  /// إعدادات التذكيرات الإيمانية
  final List<String> reminderTimes; // مواقيت التذكيرات (مثلاً: ['05:00', '13:00', '18:00'])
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
    this.isDarkMode = false,
    this.selectedFontSize = 'medium',
    this.selectedCity = '',
    this.selectedCalculationMethod = 'egyptian',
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
        'isDarkMode': isDarkMode,
        'selectedFontSize': selectedFontSize,
        'selectedCity': selectedCity,
        'selectedCalculationMethod': selectedCalculationMethod,
        'reminderTimes': reminderTimes,
        'remindersEnabled': remindersEnabled,
        'lastSurahNumber': lastSurahNumber,
        'lastAyahNumber': lastAyahNumber,
        'lastReadAt': lastReadAt,
        'favoriteSurahNumbers': favoriteSurahNumbers,
        'downloadedSurahs': downloadedSurahs,
      };

  /// من Map إلى UserBackupPayload
  factory UserBackupPayload.fromMap(Map<String, dynamic> map) => UserBackupPayload(
        isDarkMode: map['isDarkMode'] as bool? ?? false,
        selectedFontSize: map['selectedFontSize'] as String? ?? 'medium',
        selectedCity: map['selectedCity'] as String? ?? '',
        selectedCalculationMethod: map['selectedCalculationMethod'] as String? ?? 'egyptian',
        reminderTimes: List<String>.from(map['reminderTimes'] ?? []),
        remindersEnabled: map['remindersEnabled'] as bool? ?? true,
        lastSurahNumber: map['lastSurahNumber'] as int? ?? 1,
        lastAyahNumber: map['lastAyahNumber'] as int? ?? 1,
        lastReadAt: map['lastReadAt'] as String? ?? '',
        favoriteSurahNumbers: List<int>.from(map['favoriteSurahNumbers'] ?? []),
        downloadedSurahs: map['downloadedSurahs'] as Map<String, dynamic>? ?? {},
      );

  ///serialize to JSON string
  String toJson() => jsonEncode(toMap());

  /// deserialize from JSON string
  factory UserBackupPayload.fromJson(String source) =>
      UserBackupPayload.fromMap(jsonDecode(source) as Map<String, dynamic>);

  /// إنشاء نسخة مشتقة من هذا الكائن بتعديل الحقول المحددة فقط.
  UserBackupPayload copyWith({
    bool? isDarkMode,
    String? selectedFontSize,
    String? selectedCity,
    String? selectedCalculationMethod,
    List<String>? reminderTimes,
    bool? remindersEnabled,
    int? lastSurahNumber,
    int? lastAyahNumber,
    String? lastReadAt,
    List<int>? favoriteSurahNumbers,
    Map<String, dynamic>? downloadedSurahs,
  }) {
    return UserBackupPayload(
      isDarkMode: isDarkMode ?? this.isDarkMode,
      selectedFontSize: selectedFontSize ?? this.selectedFontSize,
      selectedCity: selectedCity ?? this.selectedCity,
      selectedCalculationMethod:
          selectedCalculationMethod ?? this.selectedCalculationMethod,
      reminderTimes: reminderTimes ?? this.reminderTimes,
      remindersEnabled: remindersEnabled ?? this.remindersEnabled,
      lastSurahNumber: lastSurahNumber ?? this.lastSurahNumber,
      lastAyahNumber: lastAyahNumber ?? this.lastAyahNumber,
      lastReadAt: lastReadAt ?? this.lastReadAt,
      favoriteSurahNumbers:
          favoriteSurahNumbers ?? this.favoriteSurahNumbers,
      downloadedSurahs: downloadedSurahs ?? this.downloadedSurahs,
    );
  }
}
