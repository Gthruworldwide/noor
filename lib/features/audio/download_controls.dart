/// أزرار التحميل الرئيسية مفصولة لتُختبر وحدها عند عرض 320dp وتكبير الخط.
library;

import 'package:material_ui/material_ui.dart';

class DownloadAllButton extends StatelessWidget {
  const DownloadAllButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    height: 56,
    child: FilledButton.icon(
      onPressed: onPressed,
      icon: const Icon(Icons.download_for_offline_outlined),
      label: const Text(
        'تحميل المصحف كاملًا',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    ),
  );
}

class DownloadsButton extends StatelessWidget {
  const DownloadsButton({
    super.key,
    required this.count,
    required this.onPressed,
  });

  final int count;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: SizedBox(
      height: 48,
      child: TextButton.icon(
        onPressed: onPressed,
        icon: const Icon(Icons.storage_outlined),
        label: Text(
          'التحميلات ($count)',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    ),
  );
}
