/// نماذج هوية نور. كل التصنيفات اختيارية ويختارها المستخدم صراحةً؛ لا يوجد
/// أي حقل لتاريخ الميلاد أو التدين أو المذهب أو الصحة أو الشخصية أو القدر.
/// تُستخدم هذه الحقول لتخصيص المحتوى التعليمي فقط، لا لإصدار أحكام أو تقييمات.
library;

import '../../discovery/models/daily_digest_settings.dart';

import 'adaptive_models.dart';
import 'birth_profile.dart';

enum KnowledgeInterest {
  quran,
  tafsir,
  hadith,
  hadithNarrators,
  fiqh,
  islamicHistory,
  seerah,
  prayerAndWorship;

  String get id => name;

  String get labelAr => switch (this) {
    KnowledgeInterest.quran => 'القرآن',
    KnowledgeInterest.tafsir => 'التفسير',
    KnowledgeInterest.hadith => 'الحديث',
    KnowledgeInterest.hadithNarrators => 'رواة الحديث والأسانيد',
    KnowledgeInterest.fiqh => 'الفقه',
    KnowledgeInterest.islamicHistory => 'التاريخ الإسلامي',
    KnowledgeInterest.seerah => 'السيرة النبوية',
    KnowledgeInterest.prayerAndWorship => 'الصلاة والعبادة',
  };

  static KnowledgeInterest? fromId(String id) {
    for (final value in KnowledgeInterest.values) {
      if (value.id == id) return value;
    }
    return null;
  }
}

enum AstronomyInterest {
  dailySkyEvents,
  moonObservation,
  planetaryObservation,
  meteorShowers,
  eclipses,
  ancientEgyptianAstronomy,
  historicalCalendars,
  spaceScience;

  String get id => name;

  String get labelAr => switch (this) {
    AstronomyInterest.dailySkyEvents => 'أحداث السماء اليومية',
    AstronomyInterest.moonObservation => 'رصد القمر',
    AstronomyInterest.planetaryObservation => 'رصد الكواكب',
    AstronomyInterest.meteorShowers => 'زخات الشهب',
    AstronomyInterest.eclipses => 'الكسوف والخسوف',
    AstronomyInterest.ancientEgyptianAstronomy => 'الفلك المصري القديم',
    AstronomyInterest.historicalCalendars => 'التقاويم التاريخية',
    AstronomyInterest.spaceScience => 'علوم الفضاء',
  };

  static AstronomyInterest? fromId(String id) {
    for (final value in AstronomyInterest.values) {
      if (value.id == id) return value;
    }
    return null;
  }
}

enum LearningLevel { beginner, intermediate, advanced }

String learningLevelAr(LearningLevel level) => switch (level) {
  LearningLevel.beginner => 'مبتدئ',
  LearningLevel.intermediate => 'متوسط',
  LearningLevel.advanced => 'متقدم',
};

/// مستوى غير مختار يُقرأ كـ null؛ لا نفترض مستوى للمستخدم.
LearningLevel? learningLevelFromId(String id) {
  for (final level in LearningLevel.values) {
    if (level.name == id) return level;
  }
  return null;
}

/// منطقة رصد يختارها المستخدم صراحةً. لا تُستنتج من الموقع ولا تُستخدم وحدها
/// للادّعاء بالرؤية؛ تُستخدم فقط لمطابقة وصف مصدر موجود فعلًا.
enum ObservationRegion {
  egypt,
  northAfrica,
  gulf,
  levant,
  europe,
  northAmerica,
  southAmerica,
  asia,
  oceania,
  unspecified;

  String get id => name;

  String get labelAr => switch (this) {
    ObservationRegion.egypt => 'مصر',
    ObservationRegion.northAfrica => 'شمال أفريقيا',
    ObservationRegion.gulf => 'الخليج',
    ObservationRegion.levant => 'الشام',
    ObservationRegion.europe => 'أوروبا',
    ObservationRegion.northAmerica => 'أمريكا الشمالية',
    ObservationRegion.southAmerica => 'أمريكا الجنوبية',
    ObservationRegion.asia => 'آسيا',
    ObservationRegion.oceania => 'أوقيانوسيا',
    ObservationRegion.unspecified => 'غير محدد',
  };

  static ObservationRegion fromId(String? id) =>
      ObservationRegion.values.firstWhere(
        (region) => region.id == id,
        orElse: () => ObservationRegion.unspecified,
      );
}

/// إعدادات إشعارات مستقلة. الافتراض مغلق لكل شيء عدا تنبيهات الصلاة التي
/// كانت مفعّلة أصلًا. لا تُرسل هذه الإعدادات إلى أي خادم.
class NotificationSettings {
  const NotificationSettings({
    this.prayer = true,
    this.quran = false,
    this.hadith = false,
    this.astronomy = false,
    this.observation = false,
    this.religious = false,
    this.historical = false,
    this.scientific = false,
    this.quietHoursEnabled = false,
    this.quietStartHour = 22,
    this.quietEndHour = 7,
    this.quranReminderHour = 8,
    this.hadithReminderHour = 20,
    this.religiousReminderHour = 9,
    this.historicalReminderHour = 17,
    this.scientificReminderHour = 19,
  });

  final bool prayer;
  final bool quran;
  final bool hadith;
  final bool astronomy;
  final bool observation;
  final bool religious;
  final bool historical;
  final bool scientific;
  final bool quietHoursEnabled;
  final int quietStartHour;
  final int quietEndHour;
  final int quranReminderHour;
  final int hadithReminderHour;
  final int religiousReminderHour;
  final int historicalReminderHour;
  final int scientificReminderHour;

  bool isEnabled(String channel) => switch (channel) {
    'prayer' => prayer,
    'quran' => quran,
    'hadith' => hadith,
    'astronomy' => astronomy,
    'observation' => observation,
    'religious' => religious,
    'historical' => historical,
    'scientific' => scientific,
    _ => false,
  };

  /// ساعات صحيحة فقط، وتدعم الفترة التي تعبر منتصف الليل.
  bool coversHour(int hour) {
    if (!quietHoursEnabled) return false;
    if (hour < 0 || hour > 23) return false;
    if (quietStartHour == quietEndHour) return false;
    if (quietStartHour < quietEndHour) {
      return hour >= quietStartHour && hour < quietEndHour;
    }
    return hour >= quietStartHour || hour < quietEndHour;
  }

  bool isQuiet(DateTime local) => coversHour(local.hour);

  NotificationSettings copyWith({
    bool? prayer,
    bool? quran,
    bool? hadith,
    bool? astronomy,
    bool? observation,
    bool? religious,
    bool? historical,
    bool? scientific,
    bool? quietHoursEnabled,
    int? quietStartHour,
    int? quietEndHour,
    int? quranReminderHour,
    int? hadithReminderHour,
    int? religiousReminderHour,
    int? historicalReminderHour,
    int? scientificReminderHour,
  }) => NotificationSettings(
    prayer: prayer ?? this.prayer,
    quran: quran ?? this.quran,
    hadith: hadith ?? this.hadith,
    astronomy: astronomy ?? this.astronomy,
    observation: observation ?? this.observation,
    religious: religious ?? this.religious,
    historical: historical ?? this.historical,
    scientific: scientific ?? this.scientific,
    quietHoursEnabled: quietHoursEnabled ?? this.quietHoursEnabled,
    quietStartHour: quietStartHour ?? this.quietStartHour,
    quietEndHour: quietEndHour ?? this.quietEndHour,
    quranReminderHour: quranReminderHour ?? this.quranReminderHour,
    hadithReminderHour: hadithReminderHour ?? this.hadithReminderHour,
    religiousReminderHour: religiousReminderHour ?? this.religiousReminderHour,
    historicalReminderHour:
        historicalReminderHour ?? this.historicalReminderHour,
    scientificReminderHour:
        scientificReminderHour ?? this.scientificReminderHour,
  );

  Map<String, Object?> toJson() => {
    'prayer': prayer,
    'quran': quran,
    'hadith': hadith,
    'astronomy': astronomy,
    'observation': observation,
    'religious': religious,
    'historical': historical,
    'scientific': scientific,
    'quiet_hours_enabled': quietHoursEnabled,
    'quiet_start_hour': quietStartHour,
    'quiet_end_hour': quietEndHour,
    'quran_reminder_hour': quranReminderHour,
    'hadith_reminder_hour': hadithReminderHour,
    'religious_reminder_hour': religiousReminderHour,
    'historical_reminder_hour': historicalReminderHour,
    'scientific_reminder_hour': scientificReminderHour,
  };

  factory NotificationSettings.fromJson(Map<String, dynamic> json) {
    int hour(Object? value, int fallback) {
      final parsed = value is num ? value.round() : int.tryParse('$value');
      if (parsed == null || parsed < 0 || parsed > 23) return fallback;
      return parsed;
    }

    bool flag(Object? value, bool fallback) => value is bool ? value : fallback;

    return NotificationSettings(
      prayer: flag(json['prayer'], true),
      quran: flag(json['quran'], false),
      hadith: flag(json['hadith'], false),
      astronomy: flag(json['astronomy'], false),
      observation: flag(json['observation'], false),
      religious: flag(json['religious'], false),
      historical: flag(json['historical'], false),
      scientific: flag(json['scientific'], false),
      quietHoursEnabled: flag(json['quiet_hours_enabled'], false),
      quietStartHour: hour(json['quiet_start_hour'], 22),
      quietEndHour: hour(json['quiet_end_hour'], 7),
      quranReminderHour: hour(json['quran_reminder_hour'], 8),
      hadithReminderHour: hour(json['hadith_reminder_hour'], 20),
      religiousReminderHour: hour(json['religious_reminder_hour'], 9),
      historicalReminderHour: hour(json['historical_reminder_hour'], 17),
      scientificReminderHour: hour(json['scientific_reminder_hour'], 19),
    );
  }
}

class NoorIdentity {
  const NoorIdentity({
    this.knowledgeInterests = const {},
    this.astronomyInterests = const {},
    this.learningLevel,
    this.favoriteSubjectIds = const {},
    this.observationRegion = ObservationRegion.unspecified,
    this.notification = const NotificationSettings(),
    this.digest = const DailyDigestSettings(),
    this.birthProfile,
    this.adaptive = const AdaptiveSettings(),
    this.preferredContentCategories = const {},
  });

  final Set<KnowledgeInterest> knowledgeInterests;
  final Set<AstronomyInterest> astronomyInterests;
  final LearningLevel? learningLevel;
  final Set<String> favoriteSubjectIds;
  final ObservationRegion observationRegion;
  final NotificationSettings notification;

  /// إعدادات الإشعار اليومي المجمع الساعة 07:00. الافتراض `combined`.
  final DailyDigestSettings digest;

  /// بيانات الميلاد معزولة تمامًا عن التخصيص، ولا تُجمع إلا بعد تفعيل صريح.
  final BirthProfile? birthProfile;
  final AdaptiveSettings adaptive;
  final Set<String> preferredContentCategories;

  bool get isEmpty =>
      knowledgeInterests.isEmpty &&
      astronomyInterests.isEmpty &&
      favoriteSubjectIds.isEmpty &&
      preferredContentCategories.isEmpty &&
      observationRegion == ObservationRegion.unspecified &&
      birthProfile == null &&
      adaptive.signals.isEmpty;

  static const Set<String> forbiddenKeys = {
    'birth_date',
    'birth_time',
    'birth_place',
    'faith',
    'devotion',
    'sect',
    'health',
    'personality',
    'destiny',
    'score',
    'rank',
    'zodiac',
    'horoscope',
    'compatibility',
    'medical',
    'fortune',
  };

  NoorIdentity copyWith({
    Set<KnowledgeInterest>? knowledgeInterests,
    Set<AstronomyInterest>? astronomyInterests,
    LearningLevel? learningLevel,
    bool clearLearningLevel = false,
    Set<String>? favoriteSubjectIds,
    ObservationRegion? observationRegion,
    NotificationSettings? notification,
    DailyDigestSettings? digest,
    BirthProfile? birthProfile,
    bool clearBirthProfile = false,
    AdaptiveSettings? adaptive,
    Set<String>? preferredContentCategories,
  }) => NoorIdentity(
    knowledgeInterests: knowledgeInterests ?? this.knowledgeInterests,
    astronomyInterests: astronomyInterests ?? this.astronomyInterests,
    learningLevel: clearLearningLevel
        ? null
        : (learningLevel ?? this.learningLevel),
    favoriteSubjectIds: favoriteSubjectIds ?? this.favoriteSubjectIds,
    observationRegion: observationRegion ?? this.observationRegion,
    notification: notification ?? this.notification,
    digest: digest ?? this.digest,
    birthProfile: clearBirthProfile
        ? null
        : (birthProfile ?? this.birthProfile),
    adaptive: adaptive ?? this.adaptive,
    preferredContentCategories:
        preferredContentCategories ?? this.preferredContentCategories,
  );

  Map<String, Object?> toJson() => {
    'knowledge_interests': knowledgeInterests.map((e) => e.id).toList()..sort(),
    'astronomy_interests': astronomyInterests.map((e) => e.id).toList()..sort(),
    'learning_level': learningLevel?.name,
    'favorite_subjects': favoriteSubjectIds.toList()..sort(),
    'observation_region': observationRegion.id,
    'notification': notification.toJson(),
    'digest': digest.toJson(),
    'birth_profile': birthProfile?.toJson(),
    'adaptive': adaptive.toJson(),
    'content_categories': preferredContentCategories.toList()..sort(),
  };

  factory NoorIdentity.fromJson(Map<String, dynamic> json) {
    final knowledge = <KnowledgeInterest>{};
    for (final value in _stringList(json['knowledge_interests'])) {
      final interest = KnowledgeInterest.fromId(value);
      if (interest != null) knowledge.add(interest);
    }
    final astronomy = <AstronomyInterest>{};
    for (final value in _stringList(json['astronomy_interests'])) {
      final interest = AstronomyInterest.fromId(value);
      if (interest != null) astronomy.add(interest);
    }
    final allowedFavorites = <String>{
      ...KnowledgeInterest.values.map((e) => e.id),
      ...AstronomyInterest.values.map((e) => e.id),
    };
    final notificationJson = json['notification'];
    final digestJson = json['digest'];
    final birthJson = json['birth_profile'];
    final adaptiveJson = json['adaptive'];
    return NoorIdentity(
      knowledgeInterests: knowledge,
      astronomyInterests: astronomy,
      learningLevel: learningLevelFromId(
        json['learning_level'] as String? ?? '',
      ),
      favoriteSubjectIds: _stringList(json['favorite_subjects'])
          .where(allowedFavorites.contains)
          .toSet(),
      observationRegion: ObservationRegion.fromId(
        json['observation_region'] as String?,
      ),
      notification: notificationJson is Map<String, dynamic>
          ? NotificationSettings.fromJson(notificationJson)
          : const NotificationSettings(),
      digest: digestJson is Map<String, dynamic>
          ? DailyDigestSettings.fromJson(digestJson)
          : const DailyDigestSettings(),
      birthProfile: birthJson is Map<String, dynamic>
          ? BirthProfile.fromJson(birthJson)
          : null,
      adaptive: adaptiveJson is Map<String, dynamic>
          ? AdaptiveSettings.fromJson(adaptiveJson)
          : const AdaptiveSettings(),
      preferredContentCategories: _stringList(json['content_categories'])
          .where(_allowedContentCategories.contains)
          .toSet(),
    );
  }

  static final Set<String> _allowedContentCategories = <String>{
    'religious',
    'astronomy',
    'historical',
    'scientific',
    'decans',
    'sirius',
    'calendar',
    'dendera',
    'sundials',
    'daily-life',
    'eclipses',
    'meteors',
    ...KnowledgeInterest.values.map((e) => e.id),
    ...AstronomyInterest.values.map((e) => e.id),
  };

  static List<String> _stringList(Object? value) {
    if (value is! List) return const [];
    return value
        .whereType<String>()
        .where((item) => item.isNotEmpty)
        .toList(growable: false);
  }
}
