import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/prefs.dart';
import '../../services/user_sync_service.dart';
import 'athkar_data.dart';

/// قارئ أذكار تفاعلي: كل نقرة تنقص العدّاد، مع اهتزاز خفيف وحفظ يومي.
class AthkarReaderPage extends StatefulWidget {
  const AthkarReaderPage({
    super.key,
    required this.category,
    required this.initialCounts,
    required this.onCountsChanged,
  });

  final AthkarCategoryData category;
  final Map<String, int> initialCounts;
  final ValueChanged<Map<String, int>> onCountsChanged;

  @override
  State<AthkarReaderPage> createState() => _AthkarReaderPageState();
}

class _AthkarReaderPageState extends State<AthkarReaderPage> {
  late final Map<String, int> _remaining = {...widget.initialCounts};
  Set<String> _favorites = <String>{};

  @override
  void initState() {
    super.initState();
    _loadFavorites();
  }

  Future<void> _loadFavorites() async {
    final fav = await AppPrefs.athkarFavorites();
    if (!mounted) return;
    setState(() => _favorites = fav.toSet());
  }

  Future<void> _toggleFavorite(AthkarItem item) async {
    final next = {..._favorites};
    if (next.contains(item.id)) {
      next.remove(item.id);
    } else {
      next.add(item.id);
    }
    setState(() => _favorites = next);
    final list = next.toList()..sort();
    await AppPrefs.setAthkarFavorites(list);
    await UserSyncService.instance.syncAthkarFavorites(list);
  }

  int _left(AthkarItem item) => _remaining[item.id] ?? item.repeat;

  int get _completed =>
      widget.category.items.where((item) => _left(item) <= 0).length;

  Future<void> _tapItem(AthkarItem item) async {
    final current = _left(item);
    if (current > 0) {
      HapticFeedback.lightImpact();
      setState(() => _remaining[item.id] = current - 1);
      if (current - 1 == 0) HapticFeedback.mediumImpact();
    } else {
      // إعادة الذكر بعد إتمامه، حتى يستطيع المستخدم تكراره مجددًا.
      HapticFeedback.selectionClick();
      setState(() => _remaining[item.id] = item.repeat);
    }
    await _persist();
  }

  Future<void> _resetCategory() async {
    HapticFeedback.mediumImpact();
    setState(() {
      for (final item in widget.category.items) {
        _remaining.remove(item.id);
      }
    });
    await _persist();
  }

  Future<void> _persist() async {
    final snapshot = Map<String, int>.unmodifiable(_remaining);
    await AppPrefs.saveAthkarProgress(snapshot);
    if (!mounted) return;
    widget.onCountsChanged(snapshot);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = widget.category.items.length;
    final progress = total == 0 ? 0.0 : _completed / total;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.category.titleAr),
        actions: [
          IconButton(
            tooltip: 'إعادة ضبط القسم',
            onPressed: _resetCategory,
            icon: const Icon(Icons.restart_alt),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'أُنجز $_completed من $total',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                    Text(
                      '${(progress * 100).round()}%',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 8,
                    backgroundColor: theme.colorScheme.surfaceContainerHighest,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              itemCount: widget.category.items.length,
              itemBuilder: (context, index) {
                final item = widget.category.items[index];
                return _AthkarItemCard(
                  item: item,
                  remaining: _left(item),
                  isFavorite: _favorites.contains(item.id),
                  onTap: () => _tapItem(item),
                  onToggleFavorite: () => _toggleFavorite(item),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _AthkarItemCard extends StatelessWidget {
  const _AthkarItemCard({
    required this.item,
    required this.remaining,
    required this.isFavorite,
    required this.onTap,
    required this.onToggleFavorite,
  });

  final AthkarItem item;
  final int remaining;
  final bool isFavorite;
  final VoidCallback onTap;
  final VoidCallback onToggleFavorite;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final done = remaining <= 0;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: done
          ? theme.colorScheme.primaryContainer.withValues(alpha: 0.45)
          : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: item.titleAr.isNotEmpty
                      ? Text(
                          item.titleAr,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: theme.colorScheme.primary,
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
                IconButton(
                  tooltip: isFavorite
                      ? 'إزالة من المفضلة'
                      : 'إضافة إلى المفضلة',
                  onPressed: onToggleFavorite,
                  icon: Icon(
                    isFavorite ? Icons.favorite : Icons.favorite_border,
                  ),
                  color: isFavorite ? theme.colorScheme.primary : null,
                ),
              ],
            ),
            if (item.titleAr.isNotEmpty) const SizedBox(height: 4),
            Text(
              item.text,
              textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 20, height: 1.9),
            ),
            if (item.reference.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                'المصدر: ${item.reference}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    done ? 'تمّ الذكر' : 'بقي $remaining من ${item.repeat}',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: done
                          ? theme.colorScheme.primary
                          : theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Semantics(
                  button: true,
                  label: done ? 'إعادة الذكر' : 'إنقاص العدّاد، بقي $remaining',
                  child: SizedBox(
                    height: 48,
                    child: FilledButton.tonalIcon(
                      onPressed: onTap,
                      icon: Icon(done ? Icons.refresh : Icons.check, size: 20),
                      label: Text(done ? 'إعادة' : 'تم'),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
