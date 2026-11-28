/// سؤال فلكي بمخرجات محسوبة في Worker. التطبيق يعرض جدول الحساب كما وصل،
/// ويحذف من الشرح أي رقم أو تاريخ لا يطابق الجدول. لا تُرسل بيانات الميلاد.
library;

import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../core/constants.dart';
import '../../core/di.dart';
import '../../core/failures.dart';
import '../../core/prefs.dart';
import '../../services/ai_service.dart';
import '../../widgets/common.dart';
import '../data/astronomy_ai_result.dart';
import '../data/astronomy_ai_sanitizer.dart';

class AstronomyAskScreen extends StatefulWidget {
  const AstronomyAskScreen({super.key, this.service, this.initialQuestion});

  final AiService? service;
  final String? initialQuestion;

  @override
  State<AstronomyAskScreen> createState() => _AstronomyAskScreenState();
}

class _AstronomyAskScreenState extends State<AstronomyAskScreen> {
  static final JsonEncoder _encoder = JsonEncoder.withIndent('  ');
  final TextEditingController _controller = TextEditingController();
  AstronomyAiResult? _result;
  AppFailure? _error;
  bool _loading = false;
  bool _hasEndpoint = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialQuestion != null) {
      _controller.text = widget.initialQuestion!;
    }
    _loadEndpoint();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _loadEndpoint() async {
    final saved = await AppPrefs.aiEndpoint();
    final endpoint = (saved ?? AppConstants.aiEndpoint).trim();
    if (mounted) setState(() => _hasEndpoint = endpoint.isNotEmpty);
  }

  Future<void> _ask() async {
    final question = _controller.text.trim();
    if (question.isEmpty || _loading) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await (widget.service ?? aiService).askAstronomy(question);
      if (!mounted) return;
      setState(() {
        _result = result;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error is AppFailure ? error : const ServerFailure();
      });
    }
  }

  Widget _rowCard(AstronomyToolRow row) => Card(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(row.reference.title, style: const TextStyle(fontSize: 16)),
          const SizedBox(height: 4),
          Text('الأداة: ${row.tool}'),
          if (row.reference.url != null)
            Text('المصدر: ${row.reference.source} — ${row.reference.url}')
          else
            Text('المصدر: ${row.reference.source}'),
          if (row.reference.errorMargin != null)
            Text('هامش الخطأ: ${row.reference.errorMargin}'),
          const SizedBox(height: 8),
          const Text(
            'المعاملات',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          SelectableText(
            _encoder.convert(row.params),
            style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
          ),
          const SizedBox(height: 8),
          const Text(
            'النتيجة الخام',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          SelectableText(
            _encoder.convert(row.raw),
            style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('اسأل الفلك')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: scheme.primaryContainer,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              AppConstants.astronomyDisclaimer,
              style: TextStyle(color: scheme.onPrimaryContainer),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'اسأل عن المعنى الفيزيائي لظاهرة فلكية. الأرقام والتواريخ تأتي من '
            'جدول الحساب فقط. لا تكتب تاريخ ميلادك أو إحداثياتك.',
          ),
          if (!_hasEndpoint)
            Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'ميزة السؤال غير مفعّلة بعد. افتح الإعدادات وضبط عنوان خدمة '
                'الذكاء الاصطناعي، ثم جرّب مجددًا.',
                style: TextStyle(
                  fontSize: 13,
                  color: Theme.of(context).colorScheme.secondary,
                ),
              ),
            ),
          const SizedBox(height: 14),
          TextField(
            controller: _controller,
            maxLines: 4,
            textAlign: TextAlign.right,
            decoration: const InputDecoration(
              hintText: 'مثال: ما المعنى الفيزيائي لتربيع المريخ؟',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _loading ? null : _ask,
            icon: _loading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.send_outlined),
            label: const Text('اسأل'),
          ),
          if (_error != null) ...[
            const SizedBox(height: 16),
            ErrorView(failure: _error!, onRetry: _ask),
          ],
          if (_result != null) ...[
            const SizedBox(height: 18),
            const SectionTitle('نتائج الحساب'),
            const SizedBox(height: 8),
            if (_result!.rows.isEmpty)
              const EmptyView(
                'لم تُرجع الأدوات نتائج حسابية.',
                icon: Icons.calculate_outlined,
              )
            else
              for (final row in _result!.rows) ...[
                _rowCard(row),
                const SizedBox(height: 8),
              ],
            const SectionTitle('الشرح الفلكي'),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SelectableText(
                      _result!.safeExplanation.isEmpty
                          ? 'لا يوجد شرح مطابق لنتائج الحساب.'
                          : _result!.safeExplanation,
                      style: const TextStyle(fontSize: 16, height: 1.8),
                    ),
                    if (_result!.hadUnverifiedNumbers) ...[
                      const SizedBox(height: 10),
                      Text(
                        kAstroSanitizerWarning,
                        style: TextStyle(fontSize: 12, color: scheme.error),
                      ),
                    ],
                    const Divider(),
                    Text(
                      _result!.disclaimerAr,
                      style: TextStyle(
                        fontSize: 13,
                        color: scheme.primary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
