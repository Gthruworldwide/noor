import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../core/api.dart';
import '../core/arabic.dart';
import '../core/constants.dart';
import '../core/db.dart';
import '../core/failures.dart';
import '../core/models.dart';
import '../core/proper_names.dart';

/// الأحاديث تُجلب حرفيًا من fawazahmed0/hadith-api وتُخزَّن كما هي.
/// لا يُولَّد أي نص ديني بالذكاء الاصطناعي في هذا الملف ولا في أي مكان آخر.
class HadithService {
  HadithService({ApiClient? api, AppDatabase? db})
    : _api = api ?? ApiClient(),
      _db = db ?? AppDatabase.instance;

  final ApiClient _api;
  final AppDatabase _db;

  static Map<String, Map<String, String>>? _sectionsArCache;

  /// أسماء أبواب عربية من أصل محلي موثّق، حتى لا تظهر عناوين إنجليزية.
  Future<Map<String, Map<String, String>>> _sectionsAr() async {
    final cached = _sectionsArCache;
    if (cached != null) return cached;
    final raw = await rootBundle.loadString(
      'assets/data/hadith/sections_ar.json',
    );
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    final books = decoded['books'] as Map<String, dynamic>? ?? const {};
    final result = <String, Map<String, String>>{
      for (final entry in books.entries)
        entry.key: {
          for (final section
              in (entry.value as Map<String, dynamic>).entries)
            section.key: section.value.toString(),
        },
    };
    _sectionsArCache = result;
    return result;
  }

  /// نتأكد أن إصدارات ara-* موجودة فعلًا قبل أي تحميل.
  Future<Set<String>> availableArabicEditions() async {
    final data = await _api.getJson(
      '${AppConstants.hadithBase}/editions.json',
    ) as Map<String, dynamic>;
    final names = <String>{};
    for (final value in data.values) {
      final book = value as Map<String, dynamic>;
      for (final edition in (book['collection'] as List<dynamic>? ?? [])) {
        final e = edition as Map<String, dynamic>;
        if (e['language'] == 'Arabic') names.add(e['name'] as String);
      }
    }
    return names;
  }

  Future<void> downloadBook(
    HadithBookDef book, {
    void Function(double progress)? onProgress,
  }) async {
    final available = await availableArabicEditions();
    if (!available.contains(book.edition)) {
      throw MessageFailure(
        'الإصدار ${book.edition} غير متوفر حاليًا في المصدر.',
      );
    }
    if (!await _api.hasInternet()) throw const NetworkFailure();

    final streamed = await _api.streamBytes(book.url);
    final dir = await getApplicationDocumentsDirectory();
    final part = File('${dir.path}/hadith_${book.key}.part');
    final sink = part.openWrite();
    var received = 0;
    await for (final chunk in streamed.stream) {
      sink.add(chunk);
      received += chunk.length;
      if (streamed.total != null && streamed.total! > 0) {
        onProgress?.call(received / streamed.total!);
      }
    }
    await sink.close();

    final decoded =
        jsonDecode(await part.readAsString()) as Map<String, dynamic>;
    final sections =
        (decoded['metadata']?['sections'] as Map<String, dynamic>? ?? {});
    final sectionsAr = (await _sectionsAr())[book.key] ?? const {};
    final list = (decoded['hadiths'] as List<dynamic>? ?? []);
    final hadiths = <Hadith>[];

    for (final raw in list) {
      final h = raw as Map<String, dynamic>;
      final sectionId = (h['reference']?['book'] as num?)?.toInt() ?? 0;
      final text = h['text'] as String? ?? '';
      final grades = (h['grades'] as List<dynamic>? ?? [])
          .map((g) => g.toString())
          .toList();
      hadiths.add(
        Hadith(
          bookKey: book.key,
          sectionId: sectionId,
          sectionName:
              sectionsAr[sectionId.toString()] ??
              sections[sectionId.toString()]?.toString() ??
              '',
          hadithNumber: (h['hadithnumber'] as num?)?.toInt() ?? 0,
          arabicNumber: (h['arabicnumber'] as num?)?.toInt() ?? 0,
          text: text,
          grades: grades,
          referenceBook: sectionId,
          referenceHadith: (h['reference']?['hadith'] as num?)?.toInt() ?? 0,
          searchText: ArabicText.normalize(text),
        ),
      );
    }
    await _db.saveHadiths(
      book.key,
      hadithLatinName(
        decoded['metadata']?['name']?.toString() ?? book.sourceName,
      ),
      book.edition,
      hadiths,
    );
    if (await part.exists()) await part.delete();
    onProgress?.call(1);
  }

  Future<List<Hadith>> hadiths(String bookKey, {int? sectionId}) async {
    final items = await _db.hadithsOf(bookKey, sectionId: sectionId);
    final sections = (await _sectionsAr())[bookKey];
    if (sections == null) return items;
    return [
      for (final item in items)
        item.copyWith(
          sectionName: sections[item.sectionId.toString()] ?? item.sectionName,
        ),
    ];
  }

  Future<List<String>> cachedBooks() => _db.cachedBookKeys();

  Future<bool> isCached(String key) => _db.isBookCached(key);
}
