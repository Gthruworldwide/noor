import 'package:material_ui/material_ui.dart';

import '../../core/failures.dart';
import '../../hadith/models/hadith_collection_ref.dart';
import '../../hadith/models/hadith_entry.dart';
import '../../hadith/presentation/book_screen.dart';
import '../../hadith/services/hadith_service.dart';
import '../../widgets/common.dart';

/// مكتبة الحديث الرسمية: أرشيف HadeethEnc.com المحلي، بلا أي شبكة.
///
/// كل النصوص والدرجات والتخريجات تُعرض كما وردت من المصدر، ولا يكتب
/// الذكاء الاصطناعي أي حديث.
class HadithScreen extends StatefulWidget {
  const HadithScreen({super.key});

  @override
  State<HadithScreen> createState() => _HadithScreenState();
}

class _HadithScreenState extends State<HadithScreen> {
  final HadithService _hadithService = HadithService();
  List<HadithCollectionRef> _collections = [];
  bool _loading = true;
  AppFailure? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final collections = await _hadithService.availableCollections(
        HadithLanguage.arabic,
      );
      if (!mounted) return;
      setState(() {
        _collections = collections;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = const MessageFailure('تعذّر تحميل مكتبة الحديث المحلية');
      });
    }
  }

  void _open(HadithCollectionRef collection) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => BookScreen(book: collection)),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const LoadingView('جارٍ قراءة مكتبة الحديث…');
    if (_error != null) return ErrorView(failure: _error!, onRetry: _load);
    if (_collections.isEmpty) {
      return const EmptyView(
        'لا توجد مجموعة حديث متاحة على الجهاز.',
        icon: Icons.menu_book_outlined,
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        const Text(
          'النصوص من المصدر فقط، ولا يكتب الذكاء الاصطناعي أي حديث. '
          'المصدر: HadeethEnc.com',
          style: TextStyle(fontSize: 13),
        ),
        const SizedBox(height: 12),
        ..._collections.map(
          (collection) => Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: ListTile(
              minTileHeight: 68,
              leading: Icon(
                Icons.menu_book,
                color: Theme.of(context).colorScheme.primary,
              ),
              title: Text(
                collection.titleAr,
                style: const TextStyle(fontSize: 18),
              ),
              subtitle: Text(
                '${collection.chapterCount} بابًا · '
                '${collection.hadithCount} حديثًا · HadeethEnc.com',
              ),
              trailing: const Icon(Icons.arrow_back_ios_new),
              onTap: () => _open(collection),
            ),
          ),
        ),
      ],
    );
  }
}
