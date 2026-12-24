import 'package:material_ui/material_ui.dart';

class ShortcutEntry {
  final String description;
  final List<String> keys;

  const ShortcutEntry(this.description, this.keys);
}

class ShortcutSection {
  final String title;
  final IconData icon;
  final List<ShortcutEntry> items;

  const ShortcutSection({
    required this.title,
    required this.icon,
    required this.items,
  });
}

class KeyboardShortcutsDialog extends StatelessWidget {
  const KeyboardShortcutsDialog({super.key});

  static const List<ShortcutSection> _sections = [
    ShortcutSection(
      title: 'التنقل العام والبحث',
      icon: Icons.explore_outlined,
      items: [
        ShortcutEntry('التبديل بين التبويبات الخمسة', ['Ctrl', '1 – 5']),
        ShortcutEntry('التبديل بين تبويبي المواقيت والفلك', ['Alt', '1 / 2']),
        ShortcutEntry('تبديل دوري بين المواقيت والفلك', ['Ctrl', 'Tab']),
        ShortcutEntry('فتح البحث الموحّد', ['Ctrl', 'K']),
        ShortcutEntry('بديل فتح البحث وتحديد النص', ['Ctrl', 'F']),
        ShortcutEntry('إغلاق البحث أو النوافذ المنبثقة', ['Esc']),
        ShortcutEntry('عرض دليل الاختصارات', ['F1']),
      ],
    ),
    ShortcutSection(
      title: 'المشغّل الصوتي والصوتيات',
      icon: Icons.headphones_outlined,
      items: [
        ShortcutEntry('تشغيل أو إيقاف مؤقت للتلاوة', ['Space']),
        ShortcutEntry('تقديم 10 ثوانٍ (داخل الصوتيات)', ['→']),
        ShortcutEntry('تأخير 10 ثوانٍ (داخل الصوتيات)', ['←']),
        ShortcutEntry('السورة أو المحطة التالية', ['Alt', '→']),
        ShortcutEntry('السورة أو المحطة السابقة', ['Alt', '←']),
        ShortcutEntry('تغيير القارئ (التالي / السابق)', ['Ctrl', '↓ / ↑']),
        ShortcutEntry('فتح قائمة القراء', ['Ctrl', 'R']),
        ShortcutEntry('العودة لبداية السورة', ['Home']),
        ShortcutEntry('كتم الصوت أو استعادته', ['Ctrl', 'M']),
      ],
    ),
    ShortcutSection(
      title: 'المصحف والتفسير الميسر',
      icon: Icons.menu_book_outlined,
      items: [
        ShortcutEntry('الانتقال للآية التالية / السابقة', ['↓ / ↑']),
        ShortcutEntry('السورة التالية / السابقة', ['Ctrl', '← / →']),
        ShortcutEntry('فتح التفسير الميسر للآية المحددة', ['Enter']),
        ShortcutEntry('تلاوة السورة الحالية', ['Ctrl', 'P']),
      ],
    ),
    ShortcutSection(
      title: 'الحديث الشريف (HadeethEnc)',
      icon: Icons.format_quote_outlined,
      items: [
        ShortcutEntry('الانتقال للحديث التالي / السابق', ['↓ / ↑']),
        ShortcutEntry('التركيز على بحث الأحاديث المحلي', ['/']),
        ShortcutEntry('فتح تفاصيل الحديث المحدد', ['Enter']),
        ShortcutEntry('نسخ نص الحديث وتخريجه', ['Ctrl', 'Shift', 'C']),
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        titlePadding: const EdgeInsets.fromLTRB(20, 20, 24, 8),
        contentPadding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
        title: Row(
          children: [
            Icon(Icons.keyboard_alt_outlined, color: theme.colorScheme.primary),
            const SizedBox(width: 10),
            const Expanded(
              child: Text('اختصارات لوحة المفاتيح'),
            ),
            IconButton(
              tooltip: 'إغلاق (Esc)',
              icon: const Icon(Icons.close_rounded),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: 560,
            maxHeight: 560,
          ),
          child: SizedBox(
            width: 560,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < _sections.length; i++) ...[
                    if (i > 0) const Divider(height: 24),
                    _buildSection(context, _sections[i]),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSection(BuildContext context, ShortcutSection section) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(section.icon, size: 18, color: theme.colorScheme.primary),
            const SizedBox(width: 8),
            Text(
              section.title,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: theme.colorScheme.primary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        for (final entry in section.items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    entry.description,
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
                const SizedBox(width: 12),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Wrap(
                    spacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      for (var k = 0; k < entry.keys.length; k++) ...[
                        if (k > 0)
                          Text(
                            '+',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        _KeyCapBadge(label: entry.keys[k]),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _KeyCapBadge extends StatelessWidget {
  final String label;

  const _KeyCapBadge({required this.label});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: theme.colorScheme.outlineVariant,
        ),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelMedium?.copyWith(
          fontFamily: 'monospace',
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
