/// فكّ ترميز أرشيف HadeethEnc المحلي مع تحقق صارم من عقده ومصدره.
///
/// لا يُعدّل هذا الملف أي نص: `text` و`grade` و`attribution` تُنسخ حرفيًا من
/// الأرشيف كما وردت، والدرجة لا تُنشأ إلا إذا وردت صراحة في السجل.
library;

import 'dart:convert';

import '../models/hadith_archive.dart';
import '../models/hadith_chapter.dart';
import '../models/hadith_collection.dart';
import '../models/hadith_collection_ref.dart';
import '../models/hadith_entry.dart';
import '../models/hadith_source.dart';

/// خطأ بيانات حديث محلي (ملف ناقص أو مخالف للعقد)؛ يُعرض للمستخدم برسالة
/// مفهومة ولا يُستبدل أبدًا بمحتوى مُختلق.
final class HadeethEncDataException implements Exception {
  const HadeethEncDataException(this.message);

  final String message;

  @override
  String toString() => 'HadeethEncDataException: $message';
}

/// يفكّ ترميز `assets/data/hadith/{ar,en}/hadeethenc.json` إلى نموذج العرض.
final class HadeethEncArchiveDecoder {
  const HadeethEncArchiveDecoder._();

  static const String sourceId = 'hadeethenc';
  static const String sourceName = 'HadeethEnc.com';
  static const String sourceUrl = 'https://hadeethenc.com';
  static const int schemaVersion = 1;

  /// يتحقق من الأرشيف كاملًا ثم يعيده بلغة العرض المطلوبة.
  ///
  /// يُرفض الأرشيف إذا كان:
  /// - إصدار عقده غير 1، أو لغته لا تطابق اللغة المطلوبة؛
  /// - غير موثّق صراحةً (`verified != true`) أو محجوبًا؛
  /// - مصدره ليس HadeethEnc.com أو رابطه ليس HTTPS؛
  /// - عدد أحاديثه المعلن مفقودًا أو لا يطابق العدد الفعلي؛
  /// - فيه باب أو معرّف حديث مكرر، أو نص حديث فارغ.
  static HadithArchive decode(
    String payload, {
    required HadithCollectionRef collection,
    required HadithLanguage expectedLanguage,
  }) {
    final Object? decoded;
    try {
      decoded = jsonDecode(payload);
    } on FormatException catch (error) {
      throw HadeethEncDataException(
        'الأرشيف ليس JSON صالحًا: ${error.message}',
      );
    }
    if (decoded is! Map) {
      throw const HadeethEncDataException('جذر الأرشيف يجب أن يكون كائنًا');
    }
    final root = Map<String, Object?>.from(decoded);

    final schema = _int(root['schemaVersion'], 'schemaVersion');
    if (schema != schemaVersion) {
      throw HadeethEncDataException('إصدار العقد غير مدعوم: $schema');
    }
    final languageCode = _string(root['language'], 'language');
    if (languageCode != expectedLanguage.code) {
      throw HadeethEncDataException(
        'لغة الأرشيف $languageCode لا تطابق المطلوب ${expectedLanguage.code}',
      );
    }
    if (root['verified'] != true || root['quarantined'] == true) {
      throw const HadeethEncDataException(
        'الأرشيف غير موثّق أو محجوب؛ لا يمكن عرض محتواه.',
      );
    }
    final declaredSource = _string(root['source'], 'source');
    if (declaredSource != sourceName) {
      throw HadeethEncDataException('مصدر غير متوقع: $declaredSource');
    }
    final declaredSourceUrl = _string(root['sourceUrl'], 'sourceUrl');
    if (!declaredSourceUrl.startsWith('https://')) {
      throw const HadeethEncDataException('رابط المصدر يجب أن يكون HTTPS');
    }
    final snapshotDate = _optionalString(root['snapshotDate']);
    final sha = _optionalString(root['sourceSha256']);

    final rawChapters = root['chapters'];
    if (rawChapters is! List || rawChapters.isEmpty) {
      throw const HadeethEncDataException('الأرشيف بلا أبواب');
    }
    final chapterNumbers = <int>{};
    final hadithIds = <int>{};
    final chapters = <HadithChapter>[];
    for (final rawChapter in rawChapters) {
      if (rawChapter is! Map) {
        throw const HadeethEncDataException('الباب يجب أن يكون كائنًا');
      }
      final chapterJson = Map<String, Object?>.from(rawChapter);
      final number = _int(chapterJson['number'], 'chapter.number');
      if (number <= 0 || !chapterNumbers.add(number)) {
        throw HadeethEncDataException('رقم باب غير صالح أو مكرر: $number');
      }
      final title = _string(chapterJson['title'], 'chapter.title');
      final rawHadiths = chapterJson['hadiths'];
      if (rawHadiths is! List || rawHadiths.isEmpty) {
        throw HadeethEncDataException('الباب $number بلا أحاديث');
      }
      final hadiths = <HadithEntry>[];
      for (final rawHadith in rawHadiths) {
        if (rawHadith is! Map) {
          throw const HadeethEncDataException('الحديث يجب أن يكون كائنًا');
        }
        final json = Map<String, Object?>.from(rawHadith);
        final id = _int(json['id'], 'hadith.id');
        if (id <= 0 || !hadithIds.add(id)) {
          throw HadeethEncDataException('معرّف حديث غير صالح أو مكرر: $id');
        }
        // النص يُنسخ حرفيًا كما ورد؛ لا تطبيع ولا قص ولا إعادة صياغة.
        final text = _string(json['text'], 'hadith.text');
        hadiths.add(
          HadithEntry(
            collectionId: collection.id,
            chapterNumber: number,
            chapterTitle: title,
            number: id,
            text: text,
            language: expectedLanguage,
            sourceUrl: declaredSourceUrl,
            grade: _grade(json['grade']),
            sourceName: sourceName,
            attribution: _optionalNonEmpty(json['attribution']),
            sourceId: '$id',
          ),
        );
      }
      chapters.add(
        HadithChapter(number: number, title: title, hadiths: hadiths),
      );
    }

    final declaredCount = root['hadithCount'];
    if (declaredCount is! num || declaredCount.toInt() != hadithIds.length) {
      throw HadeethEncDataException(
        'عدد الأحاديث المعلن $declaredCount لا يطابق ${hadithIds.length}',
      );
    }

    return HadithArchive(
      schemaVersion: schema,
      language: expectedLanguage,
      source: HadithSource(
        id: sourceId,
        name: sourceName,
        url: sourceUrl,
        datasetUrl: null,
        retrievedAt: snapshotDate,
        datasetVersion: snapshotDate.isEmpty ? '' : 'snapshot-$snapshotDate',
        note: sha.isEmpty ? '' : 'sourceSha256: $sha',
      ),
      collection: HadithCollection(
        id: collection.id,
        title: collection.titleFor(expectedLanguage),
        titleAr: collection.titleAr,
        author: sourceName,
        sourceUrl: declaredSourceUrl,
        chapters: chapters,
        language: expectedLanguage,
        editionCode: snapshotDate,
        note: sha.isEmpty ? '' : 'sourceSha256: $sha',
      ),
    );
  }

  /// درجة موثّقة فقط إن وردت صراحة؛ السلسلة الفارغة تعني «لا درجة» لا «صحيح».
  static HadithGrade? _grade(Object? raw) {
    final label = _optionalNonEmpty(raw);
    if (label == null) return null;
    return HadithGrade(
      label: label,
      gradedBy: '',
      sourceName: sourceName,
      sourceUrl: sourceUrl,
      sourceLabel: label,
    );
  }

  static String _string(Object? value, String where) {
    if (value is String && value.trim().isNotEmpty) return value;
    throw HadeethEncDataException('$where يجب أن يكون نصًا غير فارغ');
  }

  static String? _optionalNonEmpty(Object? value) {
    if (value is String && value.trim().isNotEmpty) return value;
    return null;
  }

  static String _optionalString(Object? value) =>
      value is String ? value.trim() : '';

  static int _int(Object? value, String where) {
    if (value is num) return value.toInt();
    throw HadeethEncDataException('$where يجب أن يكون رقمًا');
  }
}
