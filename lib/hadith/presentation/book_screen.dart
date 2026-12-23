import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../core/failures.dart';
import '../models/hadith_archive.dart';
import '../models/hadith_collection_ref.dart';
import '../models/hadith_entry.dart';
import '../services/hadith_service.dart';
import 'hadith_card.dart';

class BookScreen extends StatefulWidget {
  final HadithCollectionRef book;
  const BookScreen({required this.book, super.key});

  @override
  State<BookScreen> createState() => _BookScreenState();
}

class _BookScreenState extends State<BookScreen> {
  late HadithService _hadithService;
  HadithArchive? _archive;
  bool _loading = true;
  AppFailure? _error;
  String? _filterSection;

  @override
  void initState() {
    super.initState();
    _hadithService = HadithService();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // اللغة تحتاج Localizations، ولا يمكن قراءتها في initState.
    if (_archive == null && _error == null && _loading) {
      _loadBook();
    }
  }

  /// لغة التحميل تتوافق مع لغة واجهة المستخدم الحالية:
  /// العربية من ملفات `ar/`، والإنجليزية من ملفات `en/`.
  HadithLanguage _language(BuildContext context) {
    return Localizations.localeOf(context).languageCode == 'en'
        ? HadithLanguage.english
        : HadithLanguage.arabic;
  }

  Future<void> _loadBook() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _archive = await _hadithService.loadCollection(
        widget.book.id,
        language: _language(context),
      );
      setState(() {
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _loading = false;
        _error = MessageFailure(_errorMessage(e));
      });
    }
  }

  String _errorMessage(dynamic e) {
    final s = e.toString();
    if (s.contains('Failed to load book') || s.contains('No chapters')) {
      return s;
    }
    return 'تعذّر تحميل الكتاب';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_error != null) {
      return Center(child: Text('Error: ${_error!.message}'));
    }

    if (_archive == null || _archive!.collection.chapters.isEmpty) {
      return const Scaffold(
        body: Center(child: Text('No chapters in this book')),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(_archive!.collection.titleAr)),
      body: _buildBody(l10n),
    );
  }

  Widget _buildBody(AppLocalizations l10n) {
    final chapters = _archive!.collection.chapters;
    final searchSection = _filterSection ?? '';

    // Build horizontal section filters
    final sections = <String>{...chapters.map((c) => c.title)}
        .where((s) => s.isNotEmpty)
        .toList();

    return Column(
      children: [
        // Section filter chips
        if (sections.isNotEmpty) ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                FilterChip(
                  label: Text(l10n.allSections),
                  selected: searchSection.isEmpty,
                  onSelected: (_) {
                    setState(() => _filterSection = '');
                  },
                ),
                ...sections.map(
                  (s) => Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: FilterChip(
                      label: Text(s),
                      selected: _filterSection == s,
                      onSelected: (_) {
                        setState(() => _filterSection = s);
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
        ],

        // Hadith list expanded
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: chapters.length,
            itemBuilder: (context, i) {
              final chapter = chapters[i];

              // Filter by section if specified
              if (_filterSection != null &&
                  _filterSection!.isNotEmpty &&
                  chapter.title != _filterSection) {
                return const SizedBox.shrink();
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Chapter title
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      '${chapter.number}. ${chapter.title}',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  // Hadith entries in this chapter
                  ...chapter.hadiths
                      .map((hadith) {
                        // Filter by section
                        if (_filterSection != null &&
                            _filterSection!.isNotEmpty &&
                            !hadith.text.contains(_filterSection!)) {
                          return const SizedBox.shrink();
                        }

                        return HadithCard(
                          hadith: hadith,
                          onFavorite: () {
                            // TODO: implement favorite toggle
                            debugPrint('Favorite toggled for ${hadith.id}');
                          },
                        );
                      })
                      .where((widget) => widget != const SizedBox.shrink()),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}
