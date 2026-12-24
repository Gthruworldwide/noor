import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../core/failures.dart';
import '../data/hadeethenc_archive_decoder.dart';
import '../models/hadith_archive.dart';
import '../models/hadith_chapter.dart';
import '../models/hadith_collection_ref.dart';
import '../models/hadith_entry.dart';
import '../services/hadith_service.dart';
import 'hadith_card.dart';

class BookScreen extends StatefulWidget {
  final HadithCollectionRef book;

  /// معرّف الحديث المطلوب إبرازه عند الفتح من رابط خارجي.
  final String? initialHadithId;

  /// قسم/تصنيف الحديث المطلوب عند الفتح من رابط خارجي.
  final String? initialSectionId;

  const BookScreen({
    required this.book,
    this.initialHadithId,
    this.initialSectionId,
    super.key,
  });

  @override
  State<BookScreen> createState() => _BookScreenState();
}

class _BookScreenState extends State<BookScreen> {
  late HadithService _hadithService;
  HadithArchive? _archive;
  bool _loading = true;
  AppFailure? _error;
  int? _filterSectionId;
  String? _focusHadithId;
  HadithLanguage? _loadedLanguage;

  @override
  void initState() {
    super.initState();
    _hadithService = HadithService();
    _focusHadithId = widget.initialHadithId;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // اللغة تحتاج Localizations، ولا يمكن قراءتها في initState.
    final language = _language(context);
    if (_loadedLanguage == language) return;
    _loadedLanguage = language;
    unawaited(_loadBook(language));
  }

  /// لغة التحميل تتوافق مع لغة واجهة المستخدم الحالية:
  /// العربية من ملفات `ar/`، والإنجليزية من ملفات `en/`.
  HadithLanguage _language(BuildContext context) {
    return Localizations.localeOf(context).languageCode == 'en'
        ? HadithLanguage.english
        : HadithLanguage.arabic;
  }

  /// يحوّل `initialSectionId` (رقم التصنيف أو اسمه القديم) إلى المعرّف الرقمي.
  int? _resolveSectionId(List<HadithChapter> chapters, String? raw) {
    final value = raw?.trim() ?? '';
    if (value.isEmpty) return null;
    final parsed = int.tryParse(value);
    if (parsed != null) {
      return chapters.any((c) => c.number == parsed) ? parsed : null;
    }
    for (final chapter in chapters) {
      if (chapter.title == value) return chapter.number;
    }
    return null;
  }

  Future<void> _loadBook(HadithLanguage language) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final archive = await _hadithService.loadCollection(
        widget.book.id,
        language: language,
      );
      // تجاهل نتيجة تحميل لغة قديمة إذا تغيّرت لغة الواجهة أثناء الانتظار.
      if (!mounted || _loadedLanguage != language) return;
      final chapters = archive.collection.chapters;
      final resolvedInitial = _resolveSectionId(
        chapters,
        widget.initialSectionId,
      );
      setState(() {
        _archive = archive;
        if (resolvedInitial != null) {
          _filterSectionId = resolvedInitial;
        } else if (_filterSectionId != null &&
            !chapters.any((c) => c.number == _filterSectionId)) {
          _filterSectionId = null;
        }
        _loading = false;
      });
    } catch (e) {
      if (!mounted || _loadedLanguage != language) return;
      setState(() {
        _loading = false;
        _error = MessageFailure(_errorMessage(e, language));
      });
    }
  }

  String _errorMessage(dynamic e, HadithLanguage language) {
    final isEn = language == HadithLanguage.english;
    if (e is HadeethEncDataException) {
      return isEn
          ? 'Could not load the book'
          : 'تعذّر تحميل الكتاب: ${e.message}';
    }
    final s = e.toString();
    if (s.contains('Failed to load book') || s.contains('No chapters')) {
      return s;
    }
    return isEn ? 'Could not load the book' : 'تعذّر تحميل الكتاب';
  }

  bool _matchesFocus(HadithEntry hadith) =>
      hadith.sourceId == _focusHadithId || '${hadith.number}' == _focusHadithId;

  String _bookTitle(HadithLanguage language) {
    return _archive?.collection.title ?? widget.book.titleFor(language);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final language = _language(context);
    final isEn = language == HadithLanguage.english;
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_error != null) {
      return Scaffold(
        appBar: AppBar(title: Text(_bookTitle(language))),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${isEn ? 'Error' : 'خطأ'}: ${_error!.message}',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () => _loadBook(language),
                  icon: const Icon(Icons.refresh),
                  label: Text(isEn ? 'Retry' : 'إعادة المحاولة'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (_archive == null || _archive!.collection.chapters.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(_bookTitle(language))),
        body: Center(
          child: Text(
            isEn ? 'No chapters in this book' : 'لا توجد أبواب في هذا الكتاب',
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(_bookTitle(language))),
      body: _buildBody(l10n, isEn),
    );
  }

  Widget _buildBody(AppLocalizations l10n, bool isEn) {
    final focus = _focusHadithId;
    final allChapters = _archive!.collection.chapters;
    final focusedChapters = focus == null
        ? allChapters
        : [
            for (final chapter in allChapters)
              if (chapter.hadiths.any(_matchesFocus))
                HadithChapter(
                  number: chapter.number,
                  title: chapter.title,
                  hadiths: chapter.hadiths.where(_matchesFocus).toList(),
                ),
          ];

    // التصنيفات تُعرض بأرقامها الرقمية؛ الفلترة بالمقارنة الرقمية فقط.
    final visibleChapters = _hadithService.filterBySection(
      focusedChapters,
      sectionId: _filterSectionId,
    );

    // قائمة مسطّحة (عنوان باب ثم أحاديثه) حتى يُبنى المرئي فقط.
    final rows = <({HadithChapter chapter, HadithEntry? hadith})>[];
    for (final chapter in visibleChapters) {
      rows.add((chapter: chapter, hadith: null));
      for (final hadith in chapter.hadiths) {
        rows.add((chapter: chapter, hadith: hadith));
      }
    }

    return Column(
      children: [
        if (focus != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    isEn
                        ? 'Showing the requested hadith only'
                        : 'عرض الحديث المطلوب فقط',
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => _focusHadithId = null),
                  child: Text(isEn ? 'Show all' : 'عرض الكل'),
                ),
              ],
            ),
          ),
        // شرائح فلترة التصنيفات بالمعرّف الرقمي للباب
        if (focusedChapters.isNotEmpty) ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                FilterChip(
                  key: const ValueKey('hadith-section-all'),
                  label: Text(l10n.allSections),
                  selected: _filterSectionId == null,
                  onSelected: (_) {
                    setState(() => _filterSectionId = null);
                  },
                ),
                ...focusedChapters.map(
                  (chapter) => Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: FilterChip(
                      key: ValueKey('hadith-section-${chapter.number}'),
                      label: Text(chapter.title),
                      selected: _filterSectionId == chapter.number,
                      onSelected: (_) {
                        setState(() => _filterSectionId = chapter.number);
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
        ],

        // قائمة الأحاديث
        Expanded(
          child: rows.isEmpty
              ? Center(
                  child: Text(
                    isEn
                        ? 'No hadiths in this section'
                        : 'لا توجد أحاديث في هذا التصنيف',
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: rows.length,
                  itemBuilder: (context, i) {
                    final row = rows[i];
                    final hadith = row.hadith;
                    if (hadith == null) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          '${row.chapter.number}. ${row.chapter.title}',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      );
                    }
                    return HadithCard(
                      hadith: hadith,
                      onFavorite: () {
                        // TODO: implement favorite toggle
                        debugPrint('Favorite toggled for ${hadith.id}');
                      },
                    );
                  },
                ),
        ),
      ],
    );
  }
}
