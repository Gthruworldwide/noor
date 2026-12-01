import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/di.dart';
import '../../core/failures.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/app_localizations_ar.dart';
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
  bool _isConfigured = false;

  @override
  void initState() {
    super.initState();
    _loadConfiguration();
  }

  Future<void> _loadConfiguration() async {
    final configured = await aiService.isConfigured();
    if (mounted) setState(() => _isConfigured = configured);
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
    final l10n = AppLocalizations.of(context) ?? AppLocalizationsAr();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Text(l10n.askDescription, style: const TextStyle(fontSize: 16)),
        if (!_isConfigured)
          Padding(
            padding: EdgeInsets.only(top: 10),
            child: Text(
              l10n.notActivated,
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
          decoration: InputDecoration(
            hintText: l10n.askHint,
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
          label: Text(l10n.ask),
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
                        tooltip: l10n.copy,
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: _answer!));
                          ScaffoldMessenger.of(
                            context,
                          ).showSnackBar(SnackBar(content: Text(l10n.copied)));
                        },
                        icon: const Icon(Icons.copy_all_outlined),
                      ),
                      IconButton(
                        tooltip: l10n.share,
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
                l10n.askDisclaimer,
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
