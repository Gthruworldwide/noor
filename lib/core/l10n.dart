import 'package:flutter/widgets.dart';

/// طبقة نصوص محلية صغيرة للتطبيق العربي أولًا، مع مرادفات إنجليزية للبنية فقط.
/// لا تحتوي على أي نص ديني؛ تُستخدم للرسائل الإجرائية والتشخيصية.
class NoorL10n {
  const NoorL10n(this.locale);

  factory NoorL10n.of(BuildContext context) =>
      NoorL10n(Localizations.localeOf(context));

  final Locale locale;

  bool get isArabic => locale.languageCode == 'ar';

  String get downloadMushafTitle =>
      isArabic ? 'تحميل المصحف كاملًا' : 'Download the full Mushaf';

  String get downloadCancel => isArabic ? 'إلغاء' : 'Cancel';

  String get downloadStart => isArabic ? 'ابدأ' : 'Start';

  String get downloadBatterySettings =>
      isArabic ? 'إعدادات التطبيق' : 'App settings';

  String get downloadRetryAction => isArabic ? 'إعادة المحاولة' : 'Retry';

  String get surahRetry => isArabic ? 'أعد المحاولة' : 'Try again';

  /// لا تُعرض أيقونة «انقطاع الشبكة» مع هذه الرسالة؛ الاتصال موجود لكن المصدر لا يرد.
  String get sourceUnavailable => isArabic
      ? 'المصدر لا يستجيب الآن'
      : 'The source is not responding right now';

  String get downloadDetailsAction => isArabic ? 'التفاصيل' : 'Details';

  String downloadSequential(int count) => isArabic
      ? 'سيُحمَّل $count سورة تسلسليًا، ويمكن الاستماع إليها بدون إنترنت.'
      : '$count surahs will be downloaded one by one for offline listening.';

  String downloadEstimatedSize(String size) =>
      isArabic ? 'الحجم المتوقع: $size' : 'Estimated size: $size';

  /// رسالة iOS حرفية، تُعرض فقط عند `Platform.isIOS`.
  String get downloadKeepOpenIos => isArabic
      ? 'أبقِ التطبيق مفتوحًا وثبّته على الشاشة الرئيسية'
      : 'Keep the app open and pin it to the Home Screen';

  /// رسالة Android عن الخلفية وتحسين البطارية، مع زر فتح الإعدادات.
  String get downloadAndroidBackground => isArabic
      ? 'قد يوقف النظام التحميل في الخلفية لتوفير البطارية. اسمح للتطبيق بالعمل في الخلفية من الإعدادات.'
      : 'Android may pause background downloads to save battery. Allow background activity in settings.';

  /// الرسائل الخاصة بالمنصة؛ تُختبر مباشرة دون الاعتماد على `Platform`.
  List<String> platformDownloadHints({
    required bool isIOS,
    required bool isAndroid,
    bool isWeb = false,
  }) {
    if (isWeb) return const <String>[];
    if (isIOS) return <String>[downloadKeepOpenIos];
    if (isAndroid) return <String>[downloadAndroidBackground];
    return const <String>[];
  }
}
