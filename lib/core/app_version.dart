import 'package:package_info_plus/package_info_plus.dart';

/// احتياطي ثابت في حال تعذّر قراءة معلومات الحزمة (مثل الاختبارات).
const String kFallbackAppVersion = '1.1.0';

/// إصدار التطبيق الظاهر للمستخدم، بدون رقم البناء.
Future<String> readAppVersion() async {
  try {
    final info = await PackageInfo.fromPlatform();
    final version = info.version.trim();
    if (version.isNotEmpty) return version;
  } catch (_) {
    // نكمل بالقيمة الاحتياطية بدل إفشال شاشة الإعدادات.
  }
  return kFallbackAppVersion;
}
