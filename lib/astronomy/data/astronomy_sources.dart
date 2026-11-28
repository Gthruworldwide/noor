/// مصادر الميزة الفلكية وإسناد التراخيص. تُقرأ من أصول مضمّنة محليًا،
/// وكل رابط خارجي هنا HTTPS. لا توجد مفاتيح أو أسرار في هذا الملف.
library;

import 'package:flutter/services.dart';
import 'package:noor/core/failures.dart';

class AstronomySourceEntry {
  const AstronomySourceEntry({
    required this.id,
    required this.titleAr,
    required this.bodyAr,
    this.url,
  });

  final String id;
  final String titleAr;
  final String bodyAr;
  final String? url;
}

/// مصادر ثابتة مُراجعة؛ التاريخ بين قوسين هو تاريخ فحص المصدر.
class AstronomySourcesCatalog {
  AstronomySourcesCatalog._({
    required this.entries,
    required this.iauNotice,
    required this.engineLicense,
  });

  static const String iauNoticeAsset = 'assets/astronomy/NOTICE.md';
  static const String engineLicenseAsset =
      'assets/astronomy/ASTRONOMY_ENGINE_LICENSE.md';

  static const List<AstronomySourceEntry>
  catalogEntries = <AstronomySourceEntry>[
    AstronomySourceEntry(
      id: 'meeus',
      titleAr: 'الحساب المحلي',
      bodyAr:
          'خوارزميات Meeus عبر astronomia 1.1.1، Dart خالص بلا شبكة. '
          'المراجع والفصول والمعادلات والتحمّلات موثّقة في docs/ASTRONOMY.md.',
      url: 'https://pub.dev/packages/astronomia',
    ),
    AstronomySourceEntry(
      id: 'delta-t',
      titleAr: 'ΔT',
      bodyAr:
          'متعددات حدود Espenak–Meeus المنشورة، مع تصحيح قمري؛ '
          'ما بعد 2050 استقراء تعليمي لا رصد نهائي (فُحص 2026-11-27).',
      url: 'https://eclipse.gsfc.nasa.gov/SEcat5/deltatpoly.html',
    ),
    AstronomySourceEntry(
      id: 'horizons',
      titleAr: 'التحقق لمرة واحدة',
      bodyAr:
          'لقطة JPL Horizons لطول القمر والشمس والمريخ دقيقة النظام، '
          'تُقرأ من test/fixtures داخل الاختبارات فقط، لا من الشبكة وقت التشغيل.',
      url: 'https://ssd.jpl.nasa.gov/api/horizons.api',
    ),
    AstronomySourceEntry(
      id: 'nasa',
      titleAr: 'الكسوف والزخات',
      bodyAr:
          'كتالوج ثابت من صفحات ناسا الرسمية، باسم المصدر وتوقيت اللقطة لكل حدث. '
          'لا تُحسب رؤية الكسوف لمدينة بعينها محليًا.',
      url: 'https://science.nasa.gov/eclipses/future-eclipses/',
    ),
    AstronomySourceEntry(
      id: 'iau',
      titleAr: 'الكوكبات',
      bodyAr:
          'حدود الاتحاد الفلكي الدولي الـ88 مُرقمنة في d3-celestial بترخيص '
          'BSD-3-Clause، والإسناد الكامل في NOTICE.md داخل التطبيق.',
      url: 'https://github.com/ofrohn/d3-celestial',
    ),
    AstronomySourceEntry(
      id: 'worker-library',
      titleAr: 'مساعد الفلك بالأدوات',
      bodyAr:
          'عامل Cloudflare يستخدم astronomy-engine 2.1.19 بترخيص MIT داخل الخادم فقط. '
          'التطبيق يعرض جدول نتائج الأدوات، ولا يحمل المكتبة ولا مفتاح النموذج.',
      url: 'https://github.com/cosinekitty/astronomy#readme',
    ),
  ];

  final List<AstronomySourceEntry> entries;
  final String iauNotice;
  final String engineLicense;

  static Future<AstronomySourcesCatalog> load({AssetBundle? bundle}) async {
    final assets = bundle ?? rootBundle;
    final iauNotice = await assets.loadString(iauNoticeAsset);
    final engineLicense = await assets.loadString(engineLicenseAsset);
    if (!iauNotice.contains('BSD 3-Clause') ||
        !iauNotice.contains('IAU') ||
        !engineLicense.contains('MIT License') ||
        !engineLicense.contains('astronomy-engine 2.1.19') ||
        !engineLicense.contains('Don Cross')) {
      throw const MessageFailure('إسناد تراخيص الفلك في الأصول غير مكتمل.');
    }
    for (final entry in catalogEntries) {
      if (entry.url != null && !entry.url!.startsWith('https://')) {
        throw const MessageFailure('رابط مصدر فلكي غير مشفّر.');
      }
    }
    return AstronomySourcesCatalog._(
      entries: catalogEntries,
      iauNotice: iauNotice,
      engineLicense: engineLicense,
    );
  }
}
