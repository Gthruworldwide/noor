import 'package:material_ui/material_ui.dart';

import '../core/failures.dart';
import '../core/l10n.dart';

class LoadingView extends StatelessWidget {
  final String message;
  const LoadingView(this.message, {super.key});

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const CircularProgressIndicator(),
        const SizedBox(height: 16),
        Text(message, textAlign: TextAlign.center),
      ],
    ),
  );
}

class ErrorView extends StatelessWidget {
  final AppFailure failure;
  final VoidCallback onRetry;
  const ErrorView({super.key, required this.failure, required this.onRetry});

  /// `NetworkFailure` لا يُنتج إلا عندما يقرّر `connectivity_plus` أن الاتصال
  /// معدوم. أي خطأ آخر من الشبكة لا يعني انقطاعًا حقيقيًا، فلا تظهر أيقونة Wi-Fi.
  bool get _isOffline => failure is NetworkFailure;

  bool get _isSourceFailure =>
      failure is SourceUnavailableFailure ||
      failure is ServerFailure ||
      failure is TimeoutFailure ||
      failure is ParseFailure;

  @override
  Widget build(BuildContext context) {
    final message = _isOffline
        ? failure.message
        : _isSourceFailure
        ? NoorL10n.of(context).sourceUnavailable
        : failure.message;
    final icon = _isOffline
        ? Icons.wifi_off_rounded
        : _isSourceFailure
        ? Icons.cloud_off_outlined
        : Icons.error_outline;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: Theme.of(context).colorScheme.error),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 20),
            Semantics(
              button: true,
              child: FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: Text(NoorL10n.of(context).downloadRetryAction),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class EmptyView extends StatelessWidget {
  final String message;
  final IconData icon;
  const EmptyView(this.message, {super.key, this.icon = Icons.inbox_outlined});

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 48, color: Theme.of(context).colorScheme.outline),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
        ],
      ),
    ),
  );
}

class SectionTitle extends StatelessWidget {
  final String title;
  final Widget? trailing;
  const SectionTitle(this.title, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          title,
          style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
      ),
      ?trailing,
    ],
  );
}
