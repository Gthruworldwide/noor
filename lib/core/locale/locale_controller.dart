import 'package:material_ui/material_ui.dart';

import '../prefs.dart';

/// يتولى حفظ وقراءة لغة واجهة المستخدم (ar / en) في `AppPrefs`
/// وتحديد اتجاه العرض تلقائيًا: `RTL` للعربية، `LTR` للإنجليزية.
///
/// العربية هي اللغة الأساسية للتطبيق وفقًا للمتطلبات، وعند اختيار الإنجليزية
/// يتحول كامل التطبيق إلى اتجاه LTR بما في ذلك شاشة الإعدادات التي تحتوي
/// على خيار التبديل الواضح بين اللغتين.
class LocaleController {
  LocaleController._();

  static const String _default = 'ar';

  /// اللغة المحفوظة في التفضيلات، أو العربية افتراضيًا إذا لم يُختار بعد.
  static Future<Locale> locale() async {
    final saved = await AppPrefs.appLocale();
    final code = (saved == 'ar' || saved == 'en') ? saved : _default;
    return Locale(code);
  }

  /// يحفظ اختيار المستخدم ويعتمد `ar` أو `en` فقط.
  static Future<void> setLocale(String code) async {
    if (code != 'ar' && code != 'en') return;
    await AppPrefs.setAppLocale(code);
  }

  /// اتجاه الكتابة للغة المعطاة: `RTL` للعربية و `LTR` للإنجليزية.
  static TextDirection directionOf(Locale locale) =>
      locale.languageCode == 'ar' ? TextDirection.rtl : TextDirection.ltr;

  /// هل الاتجاه الحالي RTL (أي اللغة العربية)؟
  static bool isRtl(Locale locale) => locale.languageCode == 'ar';
}

