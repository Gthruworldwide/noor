import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/constants.dart';
import '../../core/di.dart';
import '../../core/failures.dart';
import '../../core/prefs.dart';
import '../../widgets/common.dart';

class AskScreen extends StatefulWidget {
  const AskScreen({super.key});

  @override
  State<AskScreen> createState() => _AskScreenState();
}

class _AskScreenState extends State<AskScreen> {
  final TextEditingController _controller = TextEditingController();
  String? _answer;
  bool _loading = false;
  AppFailure? _error;
  bool _hasEndpoint = false;

  @override
  void initState() {
    super.initState();
    _loadEndpoint();
  }

  Future<void> _loadEndpoint() async {
    final saved = await AppPrefs.aiEndpoint();
    final endpoint = (saved ?? AppConstants.aiEndpoint).trim();
    if (mounted) setState(() => _hasEndpoint = endpoint.isNotEmpty);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _ask() async {
    if (_controller.text.trim().isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final answer = await aiService.ask(_controller.text);
      if (!mounted) return;
      setState(() {
        _answer = answer;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e is AppFailure ? e : const ServerFailure();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        const Text(
          'اكتب سؤالك أو مشكلتك بالعامية، وستحصل على معلومة عامة مبسّطة.',
          style: TextStyle(fontSize: 16),
        ),
        if (!_hasEndpoint)
          Padding(
            padding: EdgeInsets.only(top: 10),
            child: Text(
              'ميزة السؤال غير مفعّلة بعد. افتح الإعدادات وضبط عنوان خدمة الذكاء الاصطناعي '
              '(Cloudflare Worker)، ثم جرّب مجددًا.',
              style: TextStyle(
                fontSize: 13,
                color: Theme.of(context).colorScheme.secondary,
              ),
            ),
          ),
        const SizedBox(height: 16),
        TextField(
          controller: _controller,
          maxLines: 5,
          textAlign: TextAlign.right,
          inputFormatters: [LengthLimitingTextInputFormatter(1500)],
          decoration: const InputDecoration(
            hintText: 'مثال: عليّ دين وأنا مش قادر أدفع، إيه الحكم؟',
            alignLabelWithHint: true,
          ),
        ),
        const SizedBox(height: 14),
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
        if (_answer != null) ...[
          const SizedBox(height: 20),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SelectableText(
                    _answer!,
                    style: const TextStyle(fontSize: 17, height: 1.8),
                  ),
                  const Divider(),
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'نسخ',
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: _answer!));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('تم النسخ')),
                          );
                        },
                        icon: const Icon(Icons.copy_all_outlined),
                      ),
                      IconButton(
                        tooltip: 'مشاركة',
                        onPressed: () => SharePlus.instance.share(
                          ShareParams(text: _answer!),
                        ),
                        icon: const Icon(Icons.share_outlined),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            color: Theme.of(context).colorScheme.secondaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                AppConstants.askDisclaimer,
                style: TextStyle(
                  fontSize: 14,
                  color: Theme.of(context).colorScheme.onSecondaryContainer,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
