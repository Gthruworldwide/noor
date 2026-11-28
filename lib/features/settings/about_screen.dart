/// شاشة «عن التطبيق»: تعرض شعار نور الأفقي المناسب للثيم الحالي.
/// اللوجو صورة PNG جاهزة من حزمة الهوية؛ لا تُعاد صياغته ولا يُضاف flutter_svg.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/constants.dart';
import 'sources_screen.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  /// يختار ملف اللوجو الأفقي الجاهز من حزمة الهوية حسب سطوع الثيم.
  static String logoAsset(Brightness brightness) =>
      brightness == Brightness.dark
      ? 'assets/brand/logo/noor_logo_horizontal_dark.png'
      : 'assets/brand/logo/noor_logo_horizontal_light.png';

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final logo = logoAsset(Theme.of(context).brightness);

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
          Text('نور 1.0.0', style: Theme.of(context).textTheme.titleLarge),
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
