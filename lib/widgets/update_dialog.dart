import 'package:material_ui/material_ui.dart';

import '../core/update/app_update_service.dart';
import '../core/update/app_updater_executor.dart';
import '../l10n/app_localizations.dart';

Future<void> showUpdateAvailableDialog(
  BuildContext context, {
  required AppUpdateInfo update,
  required AppUpdaterExecutor executor,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => UpdateAvailableDialog(update: update, executor: executor),
  );
}

String formatUpdateSize(int? bytes, AppLocalizations l10n) {
  if (bytes == null || bytes <= 0) return l10n.appUpdatesSizeUnknown;
  const megabyte = 1024 * 1024;
  const kilobyte = 1024;
  if (bytes >= megabyte) {
    return '${(bytes / megabyte).toStringAsFixed(1)} MB';
  }
  return '${(bytes / kilobyte).toStringAsFixed(0)} KB';
}

class UpdateAvailableDialog extends StatefulWidget {
  const UpdateAvailableDialog({
    super.key,
    required this.update,
    required this.executor,
  });

  final AppUpdateInfo update;
  final AppUpdaterExecutor executor;

  @override
  State<UpdateAvailableDialog> createState() => _UpdateAvailableDialogState();
}

class _UpdateAvailableDialogState extends State<UpdateAvailableDialog> {
  bool _busy = false;
  bool _preparing = false;
  bool _failed = false;
  String? _failureCode;
  String? _failureMessage;
  double _progress = 0;

  Future<void> _startUpdate() async {
    if (_busy) return;
    final platform = widget.executor.platform;
    final downloadsInApp =
        platform == UpdatePlatform.windows ||
        platform == UpdatePlatform.android;
    setState(() {
      _busy = true;
      _failed = false;
      _failureCode = null;
      _failureMessage = null;
      _preparing = false;
      _progress = 0;
    });
    try {
      if (downloadsInApp) {
        await widget.executor.applyUpdate(
          widget.update,
          onProgress: (value) {
            if (!mounted) return;
            setState(() {
              if (value >= 1) {
                _progress = 1;
                _preparing = true;
              } else if (value < 0) {
                _progress = -1;
                _preparing = false;
              } else {
                _progress = value.clamp(0.0, 1.0);
                _preparing = false;
              }
            });
          },
        );
        if (!mounted) return;
        if (platform == UpdatePlatform.android) {
          Navigator.of(context).pop();
          return;
        }
        setState(() => _busy = false);
      } else {
        await widget.executor.applyUpdate(widget.update, onProgress: (_) {});
        if (!mounted) return;
        Navigator.of(context).pop();
      }
    } on AppUpdateException catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _failed = true;
        _failureCode = error.code;
        _failureMessage = error.message;
        _preparing = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _failed = true;
        _failureCode = null;
        _failureMessage = null;
        _preparing = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final platform = widget.executor.platform;
    final isAndroid = platform == UpdatePlatform.android;
    final instruction = switch (platform) {
      UpdatePlatform.windows => l10n.appUpdatesRestarting,
      UpdatePlatform.android => l10n.appUpdatesAndroidInstallNote,
      _ => l10n.appUpdatesOpenBrowser,
    };
    final sizeText = formatUpdateSize(widget.update.sizeBytes, l10n);
    final notes = widget.update.releaseNotes.trim();

    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        title: Row(
          children: [
            Icon(
              Icons.system_update_alt_rounded,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(width: 8),
            Expanded(child: Text(l10n.appUpdatesAvailableTitle)),
          ],
        ),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.appUpdatesVersionLine(widget.update.version),
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.appUpdatesSizeLabel(sizeText),
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                Text(instruction, style: theme.textTheme.bodySmall),
                if (notes.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    l10n.appUpdatesNotesTitle,
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 6),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 180),
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(10),
                        child: Text(notes),
                      ),
                    ),
                  ),
                ],
                if (_busy) ...[
                  const SizedBox(height: 14),
                  if (_progress > 0 && _progress < 1 && !_preparing)
                    LinearProgressIndicator(value: _progress)
                  else
                    const LinearProgressIndicator(),
                  const SizedBox(height: 6),
                  Text(
                    _preparing
                        ? isAndroid
                              ? l10n.appUpdatesInstalling
                              : l10n.appUpdatesPreparing
                        : _progress < 0
                        ? l10n.appUpdatesDownloadingUnknown
                        : l10n.appUpdatesDownloading(
                            ((_progress.clamp(0.0, 1.0)) * 100).round(),
                          ),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
                if (_failed) ...[
                  const SizedBox(height: 10),
                  Text(
                    _failureCode == AppUpdateException.installPermissionRequired
                        ? l10n.appUpdatesInstallPermissionRequired
                        : (_failureCode == 'package_mismatch' ||
                                  _failureCode == 'signature_mismatch' ||
                                  _failureCode == 'integrity_failed'
                              ? (_failureMessage ??
                                    l10n.appUpdatesDownloadFailed)
                              : l10n.appUpdatesDownloadFailed),
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
            child: Text(l10n.appUpdatesLater),
          ),
          FilledButton.icon(
            onPressed: _busy ? null : _startUpdate,
            icon: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.download_rounded),
            label: Text(_failed ? l10n.appUpdatesRetry : l10n.appUpdatesNow),
          ),
        ],
      ),
    );
  }
}
