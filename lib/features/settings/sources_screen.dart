/// شاشة «المصادر» العامة: تعرض الخطوط وترخيصها من أصل محلي، وتربط بشاشة
/// إسناد الفلك المفصّلة. لا شبكة هنا ولا مفاتيح ولا نصوص دينية مولّدة.
library;

import 'package:material_ui/material_ui.dart';

import '../../astronomy/presentation/astronomy_sources_screen.dart';
import '../../core/failures.dart';
import '../../core/quranenc_models.dart';
import '../../services/quran_service.dart';
import '../../widgets/common.dart';

class _FontsLicenseFailure extends AppFailure {
  const _FontsLicenseFailure()
    : super('تعذّرت قراءة بيانات المصادر أو ترخيص الخطوط المضمّن. أعد فتح الشاشة.');
}

class AppSourcesScreen extends StatefulWidget {
  const AppSourcesScreen({super.key});

  @override
  State<AppSourcesScreen> createState() => _AppSourcesScreenState();
}

class _AppSourcesScreenState extends State<AppSourcesScreen> {
  static const String _fontsLicenseAsset = 'assets/fonts/FONTS_LICENSE.md';

  String? _fontsLicense;
  QuranEncTranslationInfo? _quranEncInfo;
  Object? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final license = await DefaultAssetBundle.of(context)
          .loadString(_fontsLicenseAsset);
      final quranEncInfo = await QuranService().quranEncInfo();
      if (quranEncInfo == null || !quranEncInfo.isDocumented) {
        throw const _FontsLicenseFailure();
      }
      if (!mounted) return;
      setState(() {
        _fontsLicense = license;
        _quranEncInfo = quranEncInfo;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('المصادر والتراخيص')),
      body: switch ((_loading, _error, _fontsLicense)) {
        (true, _, _) => const LoadingView('جارٍ قراءة ترخيص الخطوط...'),
        (false, _?, _) => ErrorView(
          failure: const _FontsLicenseFailure(),
          onRetry: _load,
        ),
        (false, _, final license?) => _content(context, license, _quranEncInfo!),
        _ => const LoadingView('جارٍ قراءة ترخيص الخطوط...'),
      },
    );
  }

  Widget _content(
    BuildContext context,
    String license,
    QuranEncTranslationInfo quranEncInfo,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        const Text(
          'الخطوط والمصادر أدناه مضمّنة في التطبيق للتحقق والسياق، '
          'وليست فتوى ولا تنبؤًا.',
        ),
        const SizedBox(height: 12),
        const SectionTitle('الخطوط'),
        Card(
          child: Column(
            children: const [
              ListTile(
                leading: Icon(Icons.text_fields_outlined),
                title: Text('Tajawal'),
                subtitle: Text(
                  'واجهة التطبيق — رخصة SIL Open Font License 1.1',
                ),
              ),
              ListTile(
                leading: Icon(Icons.menu_book_outlined),
                title: Text('Amiri Quran'),
                subtitle: Text('نص المصحف — رخصة SIL Open Font License 1.1'),
              ),
            ],
          ),
        ),
        ExpansionTile(
          title: const Text('نص ترخيص الخطوط (FONTS_LICENSE.md)'),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: SelectableText(license),
            ),
          ],
        ),
        const Divider(height: 32),
        const SectionTitle('مصادر القرآن والترجمة'),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.translate_outlined),
                title: const Text('QuranEnc.com'),
                subtitle: Text(
                  'ترجمة معاني القرآن: '
                  '${quranEncInfo.title} — '
                  'الإصدار ${quranEncInfo.version} — '
                  'المترجم/الجهة المُصدِرة: '
                  '${quranEncInfo.translatorLabel} — '
                  'مفتاح الترجمة: '
                  '${quranEncInfo.translationKey} — '
                  'https://quranenc.com — API والتنزيلات الكاملة '
                  '(XML/CSV/Excel): '
                  'https://quranenc.com/en/home#devs_api',
                ),
              ),
              const ListTile(
                leading: Icon(Icons.info_outline),
                title: Text('بيانات النسخة والنسبة'),
                subtitle: Text(
                  'تُحفظ بيانات النسخة في SQLite وتُعرض بجوار الترجمة: '
                  'QuranEnc.com، العنوان، الإصدار، والمترجم/الجهة المُصدِرة. '
                  'لا يُعدّل النص ولا تُترجم الحواشي آليًا؛ تُجلب أحدث نسخة '
                  'قبل كل إصدار، وتُرسل أخطاء المحتوى إلى البريد الوارد في '
                  'رسالة الإذن الأصلية.',
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 32),
        const SectionTitle('مصادر الحديث والمراجع'),
        Card(
          child: Column(
            children: const [
              ListTile(
                leading: Icon(Icons.menu_book_outlined),
                title: Text('HadeethEnc.com'),
                subtitle: Text(
                  'الموسوعة الحديثية: النصوص والتخريج والدرجة تُنقل حرفيًا كما '
                  'وردت في المصدر، ويُحفظ المعرّف الثابت للسجل، ولا تُعرض '
                  'الدرجة أو التخريج إلا إذا وُجدت صراحةً — '
                  'https://hadeethenc.com — التنزيلات الكاملة لكل لغة '
                  '(Excel/CSV/SQLite/PDF): '
                  'https://hadeethenc.com/en/home#downloads',
                ),
              ),
              ListTile(
                leading: Icon(Icons.public_outlined),
                title: Text('IslamHouse.com'),
                subtitle: Text(
                  'الموقع الإسلامي بلغات العالم (كتب ومقالات وصوت وفيديو؛ '
                  'مرجع للنشر متعدد اللغات، ولا يُستورد منه نص ديني تلقائيًا '
                  'في هذا الإصدار) — https://islamhouse.com — '
                  'للتواصل العام: admin@islamhouse.com',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Column(
            children: const [
              ListTile(
                leading: Icon(Icons.api_outlined),
                title: Text('منصة المحتوى الإسلامي للمطورين'),
                subtitle: Text(
                  'APIs وبيانات قابلة للتنزيل والوثائق — '
                  'https://dev.islamiccontent.org',
                ),
              ),
              ListTile(
                leading: Icon(Icons.code_outlined),
                title: Text('المستودع الرسمي على GitHub'),
                subtitle: Text(
                  'التوثيق والأمثلة وOpenAPI (MIT للشيفرة؛ المحتوى وفق '
                  'سياسة الاستخدام) — '
                  'https://github.com/IslamHouse-API/'
                  'multilingual-quran-hadith-islamic-content-database-api-hub',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Text(
                  'شروط استخدام المحتوى ونسبته',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                SizedBox(height: 8),
                Text(
                  '• نصوص QuranEnc وHadeethEnc تُعرض كاملة كما نشرها المصدر '
                  'دون تغيير أو اختصار أو إعادة صياغة.',
                ),
                Text(
                  '• يُذكر المصدر بوضوح: QuranEnc.com أو HadeethEnc.com أو '
                  'IslamHouse.com مع المؤلف/المترجم/الناشر.',
                ),
                Text(
                  '• تُحفظ بيانات نسخة QuranEnc ورقم إصدارها، وبصمات وبيانات '
                  'لقطة HadeethEnc؛ وتظهر نسبة المصدر قرب المحتوى.',
                ),
                Text('• تُحدَّث النسخة عند صدور نسخة أحدث من المصدر.'),
                Text(
                  '• تُرسل أخطاء QuranEnc وHadeethEnc إلى البريد المذكور في '
                  'رسالة الإذن الأصلية، ولا يُصحّح النص المنسوب للمصدر بصمت.',
                ),
                Text(
                  '• لا تُعرض إعلانات أو مواد غير لائقة بجوار القرآن أو الحديث، '
                  'ولا يُقدَّم الملخص أو ناتج الذكاء الاصطناعي على أنه النص '
                  'الأصلي.',
                ),
                Text(
                  '• المحتوى مجاني ولا يوضع خلف اشتراك أو ميزة مدفوعة. الإذن '
                  'لا يشمل تلاوات القرآن، وذكر المصدر لا يعني اعتماد المنصة للتطبيق. '
                  'راجع THIRD_PARTY_NOTICES.md وdocs/DATA_SOURCES.md.',
                ),
              ],
            ),
          ),
        ),
        const Divider(height: 32),
        Card(
          child: ListTile(
            leading: Icon(Icons.nightlight_outlined, color: scheme.primary),
            title: const Text('مصادر الفلك وتراخيصه'),
            subtitle: const Text('Meeus وIAU وastronomy-engine وغيرها'),
            trailing: const Icon(Icons.arrow_back_ios_new),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const AstronomySourcesScreen(),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
