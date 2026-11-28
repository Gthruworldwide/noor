/// شاشة المصادر والتراخيص للميزة الفلكية. تُفتح من الإعدادات فقط، وتقرأ
/// الإسناد من أصول محلية مضمّنة بلا شبكة ولا مفاتيح.
library;

import 'package:material_ui/material_ui.dart';
import 'package:noor/core/failures.dart';
import 'package:noor/widgets/common.dart';

import '../data/astronomy_sources.dart';
import '../models/sky_models.dart';

class _SourcesAssetFailure extends AppFailure {
  const _SourcesAssetFailure()
    : super('تعذّرت قراءة إسناد مصادر الفلك المضمّن. أعد فتح الشاشة.');
}

class AstronomySourcesScreen extends StatefulWidget {
  const AstronomySourcesScreen({super.key, this.bundle});

  /// يُستخدم في الاختبارات لتمرير حزمة أصول بديلة.
  final AssetBundle? bundle;

  @override
  State<AstronomySourcesScreen> createState() => _AstronomySourcesScreenState();
}

class _AstronomySourcesScreenState extends State<AstronomySourcesScreen> {
  AstronomySourcesCatalog? _catalog;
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
      final catalog = await AstronomySourcesCatalog.load(bundle: widget.bundle);
      if (!mounted) return;
      setState(() {
        _catalog = catalog;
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
      appBar: AppBar(title: const Text('مصادر الفلك وتراخيصه')),
      body: switch ((_loading, _error, _catalog)) {
        (true, _, _) => const LoadingView('جارٍ قراءة إسناد المصادر...'),
        (false, _?, _) => ErrorView(
          failure: const _SourcesAssetFailure(),
          onRetry: _load,
        ),
        (false, _, final catalog?) => _content(context, catalog),
        _ => const LoadingView('جارٍ قراءة إسناد المصادر...'),
      },
    );
  }

  Widget _content(BuildContext context, AstronomySourcesCatalog catalog) {
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Text(
          'كل رقم فلكي في التطبيق إما من المحرك المحلي أو من جدول نتائج الأدوات. '
          'المصادر أدناه للتحقق والسياق، وليست فتوى ولا تنبؤًا.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 8),
        Text(
          kAstronomyDisclaimer,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: scheme.primary),
        ),
        const SizedBox(height: 12),
        for (final entry in catalog.entries)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.titleAr,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(entry.bodyAr),
                  if (entry.url != null) ...[
                    const SizedBox(height: 6),
                    SelectableText(
                      entry.url!,
                      style: TextStyle(color: scheme.primary, fontSize: 12),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ExpansionTile(
          title: const Text('ترخيص IAU وحدود الكوكبات (BSD-3-Clause)'),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: SelectableText(catalog.iauNotice),
            ),
          ],
        ),
        ExpansionTile(
          title: const Text('ترخيص astronomy-engine 2.1.19 (MIT)'),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: SelectableText(catalog.engineLicense),
            ),
          ],
        ),
      ],
    );
  }
}
