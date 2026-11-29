/// نصوص واجهة القبة السماوية بالعربية والإنجليزية.
/// لا يحتوي على أي نص ديني أو تفسيري للظواهر الفلكية.
library;

import 'package:flutter/widgets.dart';

class PlanetariumL10n {
  const PlanetariumL10n(this.locale);
  final Locale locale;
  bool get isAr => locale.languageCode == 'ar';

  // --- عناوين ---
  String get title => isAr ? 'القبة السماوية' : 'Planetarium';
  String get subtitle => isAr
      ? 'شمس وقمر وكواكب ونجوم فوق رأسك، دون إنترنت'
      : 'Sun, Moon, planets and stars above you — offline';
  String get skyConditionLabel => isAr ? 'حالة السماء' : 'Sky condition';
  String get localTime => isAr ? 'الوقت المحلي' : 'Local time';
  String get domeSemantics => isAr
      ? 'قبة سماوية تفاعلية: اسحب للتدوير، قرّب للتكبير، واضغط على جرم لعرض دليل الرؤية.'
      : 'Interactive sky dome: drag to rotate, pinch to zoom, tap a body for a viewing guide.';

  // --- التحكم ---
  String get nowButton => isAr ? 'الآن' : 'Now';
  String get liveCompassOn => isAr ? 'إيقاف التوجيه الحي' : 'Live compass: on';
  String get liveCompassOff =>
      isAr ? 'تفعيل التوجيه الحي' : 'Live compass: off';
  String get liveCompassTooltipOn =>
      isAr ? 'تتبع اتجاه الهاتف عبر البوصلة والميل' : 'Follow phone heading';
  String get liveCompassTooltipOff =>
      isAr ? 'التحكم اليدوي بالتدوير والتكبير' : 'Manual pan and zoom';
  String get timeScrubberHint => isAr
      ? 'حرك الوقت للأمام أو الخلف (± ٢٤ ساعة)'
      : 'Move time forward or back (± 24 hours)';
  String get scrubbingLabel => isAr ? 'الوقت المختار' : 'Selected time';

  // --- بطاقة الرؤية ---
  String get inspectorTitle => isAr ? 'دليل الرؤية' : 'Viewing guide';
  String get howToFind => isAr ? 'كيف تجده في السماء؟' : 'How to find it?';
  String get howToIdentify =>
      isAr ? 'كيف تميّزه بالعين المجردة؟' : 'How to identify it?';
  String get scientificValues => isAr ? 'قيم علمية دقيقة' : 'Scientific values';
  String get sourceLabel => isAr ? 'المصدر' : 'Source';
  String get belowHorizon => isAr ? 'تحت الأفق' : 'Below horizon';
  String get visibleNow => isAr ? 'يُرى بوضوح الآن' : 'Clearly visible now';
  String get needsBinoculars => isAr ? 'يحتاج إلى منظار' : 'Needs binoculars';
  String get needsTelescope => isAr ? 'يحتاج إلى تلسكوب' : 'Needs telescope';
  String get daylight => isAr ? 'السماء مضيئة' : 'Sky too bright';

  // --- حالة ---
  String get loading => isAr ? 'جارٍ حساب السماء…' : 'Computing sky…';
  String get error =>
      isAr ? 'تعذّر عرض القبة السماوية' : 'Planetarium unavailable';
  String get retry => isAr ? 'إعادة المحاولة' : 'Retry';
  String get noLocation => isAr
      ? 'لا يوجد موقع رصد؛ يُستخدم موقع افتراضي.'
      : 'No observing site; default site used.';

  String get bodiesAboveHorizon =>
      isAr ? 'جرم فوق الأفق' : 'bodies above horizon';
  String get viewLabel => isAr ? 'عرض' : 'View';
  String get constellationPrefix => isAr ? 'كوكبة' : 'Constellation';
  String get compassUnavailable => isAr
      ? 'البوصلة غير متاحة على هذا الجهاز. استمرّ في التدوير والتكبير يدويًا.'
      : 'Compass unavailable on this device. Manual pan and zoom remain active.';
  String get compassPermissionDenied => isAr
      ? 'تم رفض الوصول إلى المستشعر. فعّل الإذن من إعدادات الجهاز، أو استخدم التدوير اليدوي.'
      : 'Sensor access denied. Enable permission in device settings, or use manual pan and zoom.';
  String get skyComputationError => isAr
      ? 'تعذّر حساب المواضع لهذا الوقت؛ عُرضت اللقطة السابقة.'
      : 'Could not compute positions for this time; the previous view is shown.';
  String get skySource => isAr
      ? 'حسابات فلكية محلية موثقة (خوارزميات Meeus وبيانات NASA) وحدود كوكبات IAU'
      : 'Verified local astronomy calculations (Meeus algorithms and NASA data) and IAU constellation boundaries';
  String get skyDisclaimer => isAr
      ? 'هذه معلومات فلكية تعليمية عامة؛ القدر مرجع بصري تقريبي، والرؤية الفعلية تعتمد على الغيوم والإضاءة المحلية.'
      : 'General educational astronomy information; magnitude is an approximate visual guide, and actual visibility depends on clouds and local light.';
}
