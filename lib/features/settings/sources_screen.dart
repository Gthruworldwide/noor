/// شاشة «المصادر» العامة: تعرض الخطوط وترخيصها من أصل محلي، وتربط بشاشة
/// إسناد الفلك المفصّلة. لا شبكة هنا ولا مفاتيح ولا نصوص دينية مولّدة.
library;

import 'package:material_ui/material_ui.dart';

import '../../astronomy/presentation/astronomy_sources_screen.dart';
import '../../core/failures.dart';
import '../../widgets/common.dart';

class _FontsLicenseFailure extends AppFailure {
  const _FontsLicenseFailure()
    : super('تعذّرت قراءة ترخيص الخطوط المضمّن. أعد فتح الشاشة.');
}

class AppSourcesScreen extends StatefulWidget {
  const AppSourcesScreen({super.key});

  @override
  State<AppSourcesScreen> createState() => _AppSourcesScreenState();
}

class _AppSourcesScreenState extends State<AppSourcesScreen> {
  static const String _fontsLicenseAsset = 'assets/fonts/FONTS_LICENSE.md';

  String? _fontsLicense;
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
      if (!mounted) return;
      setState(() {
        _fontsLicense = license;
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
        (false, _, final license?) => _content(context, license),
        _ => const LoadingView('جارٍ قراءة ترخيص الخطوط...'),
      },
    );
  }

  Widget _content(BuildContext context, String license) {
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
