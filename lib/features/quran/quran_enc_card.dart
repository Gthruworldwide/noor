import 'package:material_ui/material_ui.dart';

import '../../core/quranenc_models.dart';

/// بطاقة عرض ترجمة QuranEnc.com مع بيانات المصدر والإصدار والمترجم كما وردت.
///
/// النص المعروض هو `ayah.text` حرفيًا؛ لا تُستخدم `searchText` للعرض ولا
/// يُعاد تنسيق النص أو الحواشي.
class QuranEncTranslationCard extends StatelessWidget {
  const QuranEncTranslationCard({required this.passage, super.key});

  final QuranEncPassage passage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final info = passage.info;
    final ayah = passage.ayah;
    final textDirection = info.direction == 'rtl'
        ? TextDirection.rtl
        : TextDirection.ltr;
    final footnotes = ayah.footnotes;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(
          alpha: 0.35,
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: theme.colorScheme.primary.withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'الترجمة (${info.sourceName})',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text('العنوان: ${info.title}', style: theme.textTheme.bodySmall),
          const SizedBox(height: 8),
          SelectableText(
            ayah.text,
            textDirection: textDirection,
            textAlign: textDirection == TextDirection.rtl
                ? TextAlign.right
                : TextAlign.left,
            style: const TextStyle(
              fontFamily: 'Tajawal',
              fontSize: 16,
              height: 1.7,
            ),
          ),
          if (footnotes != null && footnotes.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              'الحواشي:',
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            SelectableText(
              footnotes,
              textDirection: textDirection,
              textAlign: textDirection == TextDirection.rtl
                  ? TextAlign.right
                  : TextAlign.left,
              style: theme.textTheme.bodySmall?.copyWith(height: 1.6),
            ),
          ],
          const Divider(height: 20),
          Text('المصدر: ${info.sourceName}', style: theme.textTheme.bodySmall),
          Text(
            'اسم المترجم/الجهة المُصدِرة: ${info.translatorLabel}',
            style: theme.textTheme.bodySmall,
          ),
          Text('الإصدار: ${info.version}', style: theme.textTheme.bodySmall),
          Text(
            'مفتاح الترجمة: ${info.translationKey}',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
