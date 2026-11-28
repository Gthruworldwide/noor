/// شاشة «عن التطبيق»: تعرض شعار نور الأفقي المناسب للثيم الحالي.
/// اللوجو صورة PNG جاهزة من حزمة الهوية؛ لا تُعاد صياغته ولا يُضاف flutter_svg.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/constants.dart';
import '../../core/prefs.dart';
import 'request_diagnostics_screen.dart';
import 'sources_screen.dart';

class AboutScreen extends StatefulWidget {
  const AboutScreen({super.key});

  /// يختار ملف اللوجو الأفقي الجاهز من حزمة الهوية حسب سطوع الثيم.
  static String logoAsset(Brightness brightness) =>
      brightness == Brightness.dark
      ? 'assets/brand/logo/noor_logo_horizontal_dark.png'
      : 'assets/brand/logo/noor_logo_horizontal_light.png';

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
  int _versionTaps = 0;
  bool _developerMode = false;

  @override
  void initState() {
    super.initState();
    AppPrefs.developerMode().then((enabled) {
      if (!mounted) return;
      setState(() => _developerMode = enabled);
    });
  }

  Future<void> _onVersionTap() async {
    _versionTaps++;
    if (_versionTaps < 7) return;
    _versionTaps = 0;
    final next = !_developerMode;
    await AppPrefs.setDeveloperMode(next);
    if (!mounted) return;
    setState(() => _developerMode = next);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(next ? 'تم تفعيل وضع المطوّر' : 'تم إيقاف وضع المطوّر'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final logo = AboutScreen.logoAsset(Theme.of(context).brightness);

    return Scaffold(
      appBar: AppBar(title: const Text('عن التطبيق')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          Semantics(
            label: 'شعار نور',
            child: Image.asset(
              logo,
              semanticLabel: 'شعار نور',
              fit: BoxFit.contain,
            ),
          ),
          const SizedBox(height: 20),
          Semantics(
            button: true,
            child: GestureDetector(
              onTap: _onVersionTap,
              child: Text(
                'نور 1.0.0',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
          ),
          if (_developerMode) ...[
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'وضع المطوّر مفعّل',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            const SizedBox(height: 8),
            Card(
              child: ListTile(
                leading: Icon(Icons.bug_report_outlined, color: scheme.primary),
                title: const Text('تشخيص الشبكة'),
                subtitle: const Text('آخر ٢٠ خطأً: النوع والرمز والمضيف'),
                trailing: const Icon(Icons.arrow_back_ios_new),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const RequestDiagnosticsScreen(),
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
          const Text(
            'تطبيق عربي للمواقيت والمصحف والاستماع والأحاديث، مع ميزات فلكية '
            'تعليمية. بياناتك محفوظة على جهازك.',
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                AppConstants.aiPrivacyNotice,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              leading: Icon(Icons.description_outlined, color: scheme.primary),
              title: const Text('المصادر والتراخيص'),
              subtitle: const Text('الخطوط، تراخيصها، ومصادر الميزات'),
              trailing: const Icon(Icons.arrow_back_ios_new),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const AppSourcesScreen(),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
