import 'package:material_ui/material_ui.dart';

import '../models/hadith_entry.dart' as hadith_entry;

class HadithCard extends StatelessWidget {
  const HadithCard({required this.hadith, required this.onFavorite, super.key});

  final hadith_entry.HadithEntry hadith;
  final VoidCallback onFavorite;

  bool get _isEnglish => hadith.language == hadith_entry.HadithLanguage.english;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reference = _isEnglish
        ? 'Hadith ${hadith.number} — ${hadith.chapterTitle}'
        : '${hadith.chapterNumber}. حديث ${hadith.number} من ${hadith.chapterTitle}';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Reference line
            Text(reference, style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),

            // Source badge only when the data explicitly names a source.
            if (hadith.hasSource) ...[
              _sourceBadge(context),
              if (hadith.hasSourceId) _sourceIdRow(theme),
              const SizedBox(height: 8),
            ],

            // Hadith text - displayed adaptively to prevent cutoff
            ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: 0,
                maxHeight: double.infinity,
              ),
              child: SelectableText(
                hadith.text,
                style: const TextStyle(
                  fontSize: 19,
                  height: 1.8,
                  fontFamily: 'Amiri',
                ),
                textAlign: _isEnglish ? TextAlign.left : TextAlign.right,
              ),
            ),
            const SizedBox(height: 8),

            // Grade line (only if documented)
            if (hadith.hasGrade) _gradeRow(theme),

            // Attribution line (only when present verbatim in the data)
            if (hadith.hasAttribution) _attributionRow(theme),

            // Narrator (only if available)
            if (hadith.hasNarrator) _narratorRow(theme),

            const Divider(),

            // Action row
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Copy button
                Tooltip(
                  message: _isEnglish ? 'Copy' : 'نسخ',
                  child: IconButton(
                    icon: const Icon(Icons.copy_all_outlined),
                    tooltip: _isEnglish ? 'Copy' : 'نسخ',
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(_isEnglish ? 'Copied' : 'تم النسخ'),
                        ),
                      );
                    },
                  ),
                ),

                // Share button
                Tooltip(
                  message: _isEnglish ? 'Share' : 'مشاركة',
                  child: IconButton(
                    icon: const Icon(Icons.share_outlined),
                    tooltip: _isEnglish ? 'Share' : 'مشاركة',
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(_isEnglish ? 'Shared' : 'تمت المشاركة'),
                        ),
                      );
                    },
                  ),
                ),

                // Favorite button
                Tooltip(
                  message: _isEnglish ? 'Favorite' : 'مفضلة',
                  child: IconButton(
                    icon: Icon(
                      Icons.favorite_border,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                    tooltip: _isEnglish ? 'Favorite' : 'مفضلة',
                    onPressed: onFavorite,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// شارة تعرض المصدر فقط عندما يوفّره الحديث صراحةً في بياناته.
  Widget _sourceBadge(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final label = _isEnglish
        ? 'Source: ${hadith.sourceName}'
        : 'المصدر: ${hadith.sourceName}';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.primary.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.verified_outlined, size: 14, color: scheme.primary),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 11,
                color: scheme.onSurface.withValues(alpha: 0.8),
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  /// يعرض المعرّف الثابت للسجل في المصدر كما ورد، دون استنتاجه.
  Widget _sourceIdRow(ThemeData theme) => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Text(
      _isEnglish
          ? 'Source record ID: ${hadith.sourceId}'
          : 'معرّف السجل في المصدر: ${hadith.sourceId}',
      style: theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.onSurface.withValues(alpha: 0.75),
      ),
    ),
  );

  /// تعرض نص الدرجة كما ورد مع مصدره، ولا تعرض شيئًا إن لم تكن موثقة.
  Widget _gradeRow(ThemeData theme) {
    final grade = hadith.grade!;
    final label = _isEnglish
        ? 'Grade: ${grade.label} — ${grade.sourceName}'
        : 'الدرجة: ${grade.label} — ${grade.sourceName}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(Icons.star, size: 14, color: Colors.amber),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// تعرض التخريج كما ورد حرفيًا، دون استنتاجه أو إكماله.
  Widget _attributionRow(ThemeData theme) {
    final label = _isEnglish
        ? 'Attribution: ${hadith.attribution}'
        : 'التخريج: ${hadith.attribution}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(
              Icons.menu_book_outlined,
              size: 14,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.85),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _narratorRow(ThemeData theme) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(
            Icons.person,
            size: 14,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            _isEnglish
                ? 'Narrator: ${hadith.narrator}'
                : 'الراوي: ${hadith.narrator}',
            style: theme.textTheme.bodySmall?.copyWith(
              fontStyle: FontStyle.italic,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.8),
            ),
          ),
        ),
      ],
    ),
  );
}
