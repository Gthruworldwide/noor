/// تنسيق الأرقام في قسم الفلك. الافتراضي الأرقام الهندية العربية، ويمكن
/// تغييره من الإعدادات إلى الأرقام اللاتينية؛ التنسيق عبر حزمة `intl`.
library;

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../../../core/prefs.dart';

class SkyNumerals {
  SkyNumerals._();

  /// تتغير مباشرة من شاشة الإعدادات، فتُحدَّث النصوص المعروضة بلا إعادة فتح.
  static final ValueNotifier<bool> arabicIndic = ValueNotifier<bool>(true);

  static Future<void> load() async =>
      arabicIndic.value = await AppPrefs.astronomyArabicDigits();

  static Future<void> setEnabled(bool enabled) async {
    arabicIndic.value = enabled;
    await AppPrefs.setAstronomyArabicDigits(enabled);
  }

  static String format(num value, {int digits = 0}) {
    final locale = arabicIndic.value ? 'ar_EG' : 'en_US';
    return NumberFormat.decimalPatternDigits(
      locale: locale,
      decimalDigits: digits,
    ).format(value);
  }

  static String fixed(num value, {int digits = 1}) =>
      format(value, digits: digits);

  static String percent(num value, {int digits = 1}) =>
      '${fixed(value, digits: digits)}٪';

  /// يحوّل أرقام نص جاهز (مثل وقت Material) إلى الهندية العربية عند الطلب.
  static String digits(String source) {
    if (!arabicIndic.value) return source;
    const western = '0123456789';
    const eastern = '٠١٢٣٤٥٦٧٨٩';
    return source.replaceAllMapped(RegExp(r'[0-9]'), (match) {
      final index = western.indexOf(match[0]!);
      return eastern[index];
    });
  }
}

/// نص رقمي يستجيب لتغيير إعداد الأرقام أثناء التشغيل.
class SkyNumber extends StatelessWidget {
  const SkyNumber(
    this.value, {
    super.key,
    this.digits = 0,
    this.style,
    this.textAlign,
  });

  final num value;
  final int digits;
  final TextStyle? style;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: SkyNumerals.arabicIndic,
    builder: (context, arabic, _) => Text(
      SkyNumerals.format(value, digits: digits),
      style: style,
      textAlign: textAlign,
    ),
  );
}
