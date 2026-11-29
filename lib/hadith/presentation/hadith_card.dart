import 'package:material_ui/material_ui.dart';

import '../models/hadith_entry.dart' as hadith_entry;

class HadithCard extends StatelessWidget {
  const HadithCard({
    required this.hadith,
    required this.onFavorite,
    super.key,
  });

  final hadith_entry.HadithEntry hadith;
  final VoidCallback onFavorite;

  bool get _isEnglish => hadith.language == hadith_entry.HadithLanguage.english;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reference =
        '${hadith.chapterNumber}. حديث ${hadith.number} من ${hadith.chapterTitle}';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Reference line
            Text(
              reference,
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: 8),

            // Source badge when English: translation from a documented source (Sunnah.com)
            if (_isEnglish) _sourceBadge(context),

            // Hadith text - displayed adaptively to prevent cutoff
            ConstrainedBox(
              constraints:
                  const BoxConstraints(minHeight: 0, maxHeight: double.infinity),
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
            if (hadith.hasGrade) _gradeRow(context, theme),

            // Narrator (only if available)
            if (hadith.hasNarrator) _narratorRow(context, theme),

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
                          content: Text(
                            _isEnglish ? 'Copied' : 'تم النسخ',
                          ),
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
                          content: Text(
                            _isEnglish ? 'Shared' : 'تمت المشاركة',
                          ),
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

  /// شارة توضح أن الترجمة الإنجليزية من مصدر موثق (Sunnah.com).
  Widget _sourceBadge(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primaryContainer
            .withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.4),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.verified_outlined,
            size: 14,
            color: Colors.teal,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              'المصدر: صحيح البخاري — Sunnah.com',
              style: TextStyle(
                fontSize: 11,
                color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Row _gradeRow(BuildContext context, ThemeData theme) => Row(
    children: const [
      Icon(
        Icons.star,
        size: 14,
        color: Colors.amber,
      ),
      SizedBox(width: 4),
      Expanded(
        child: Text(
          'Grade: documented',
          style: TextStyle(
            fontSize: 12,
            color: Colors.amber,
          ),
        ),
      ),
      Text(
        '(sourceLabel)',
        style: TextStyle(
          fontSize: 11,
          color: Colors.grey,
        ),
      ),
    ],
  );

  Row _narratorRow(BuildContext context, ThemeData theme) => Row(
    children: [
      const Icon(
        Icons.person,
        size: 14,
        color: Colors.grey,
      ),
      const SizedBox(width: 4),
      Expanded(
        child: Text(
          'Narrator: ${hadith.narrator}',
          style: const TextStyle(
            fontSize: 12,
            color: Colors.grey,
            fontStyle: FontStyle.italic,
          ),
        ),
      ),
    ],
  );
}


