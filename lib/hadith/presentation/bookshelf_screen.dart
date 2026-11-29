import 'package:material_ui/material_ui.dart';

import '../../core/failures.dart';
import '../services/hadith_service.dart';
import '../models/hadith_entry.dart';
import '../models/hadith_collection_ref.dart';

class BookshelfScreen extends StatefulWidget {
  const BookshelfScreen({super.key});

  @override
  State<BookshelfScreen> createState() => _BookshelfScreenState();
}

class _BookshelfScreenState extends State<BookshelfScreen> {
  late HadithService _hadithService;
  List<HadithCollectionRef> _collections = [];
  bool _loading = true;
  AppFailure? _error;

  @override
  void initState() {
    super.initState();
    _hadithService = HadithService();
    _loadCollections();
  }

  Future<void> _loadCollections() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final manifest = await _hadithService.loadManifest();
      setState(() {
        _collections = manifest.collectionsFor(HadithLanguage.arabic);
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _loading = false;
        _error = MessageFailure('تعذّر تحميل مكتبة الحديث');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Text('Error: ${_error!.message}'),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Hadith Library'),
      ),
      body: _collections.isEmpty
          ? const Center(
              child: Text('No collections available currently'),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _collections.length,
              itemBuilder: (context, i) {
                final collection = _collections[i];
                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ListTile(
                    leading: Icon(
                      Icons.menu_book,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    title: Text(collection.titleAr),
                    subtitle: Text(
                        '${collection.chapterCount} chapters, ${collection.hadithCount} hadith'),
                    trailing: const Icon(
                      Icons.download,
                      color: Colors.grey,
                    ),
                    onTap: () {
                      debugPrint('Opening collection: ${collection.id}');
                    },
                  ),
                );
              },
            ),
    );
  }
}
