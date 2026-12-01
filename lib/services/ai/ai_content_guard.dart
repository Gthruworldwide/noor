import 'dart:convert';

import '../../core/failures.dart';

const int kAiMinQuestionChars = 5;
const int kAiMaxQuestionChars = 1500;
const int kAiMaxAnswerChars = 4000;
const int kAiMaxRefsChars = 8000;
const int kAiMaxAyahNumber = 286;
const int kAiMaxHadithNumber = 100000;
const int kAiMaxRefs = 20;

const Set<String> kAiHadithBooks = {
  'bukhari',
  'muslim',
  'abudawud',
  'tirmidhi',
  'nasai',
  'ibnmajah',
  'malik',
  'nawawi',
  'qudsi',
};

final RegExp _controlChars = RegExp(
  r'[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F]',
);

/// Same client-side limit as the Worker; rejects control bytes before sending.
final RegExp _sourceClaim = RegExp(
  r'(?:قال\s+تعالى|قال\s+رسول\s+الله|قال\s+النبي|رواه\s+(?:البخاري|مسلم|أبو\s+داود|الترمذي|النسائي|ابن\s+ماجه|مالك)|عن\s+\S+\s+(?:رضي\s+الله\s+عنه|قال)|درجة\s+(?:الحديث|الإسناد)|إسناد\s+الحديث)',
);

/// Matches the Worker's question normalization and length window.
String normalizeAiQuestion(String raw) {
  if (_controlChars.hasMatch(raw)) {
    throw const MessageFailure('السؤال يحتوي رموزًا غير مسموحة.');
  }
  final collapsed = raw.replaceAll(RegExp(r'[ \t\r\n]+'), ' ').trim();
  if (collapsed.length < kAiMinQuestionChars) {
    throw const MessageFailure('اكتب سؤالًا أوضح (5 أحرف على الأقل).');
  }
  if (collapsed.length > kAiMaxQuestionChars) {
    throw const MessageFailure('السؤال طويل جدًا. اختصره إلى 1500 حرف.');
  }
  return collapsed;
}

/// Rejects provider output that tries to present a verse/hadith as canon.
String validateAiAnswer(String? raw) {
  final text = raw?.trim() ?? '';
  if (text.isEmpty ||
      text.length > kAiMaxAnswerChars ||
      _controlChars.hasMatch(text) ||
      _sourceClaim.hasMatch(text)) {
    throw const AiUnavailableFailure();
  }
  return text;
}

/// Parses only the JSON envelope; every item is filtered by [sanitizeAiRefs].
List<Map<String, dynamic>> parseAiRefs(String? raw) {
  final text = raw?.trim() ?? '';
  if (text.isEmpty ||
      text.length > kAiMaxRefsChars ||
      _controlChars.hasMatch(text)) {
    throw const AiUnavailableFailure();
  }
  final Object? decoded;
  try {
    decoded = jsonDecode(text);
  } on FormatException {
    throw const AiUnavailableFailure();
  }
  if (decoded is! Map || decoded['refs'] is! List) {
    throw const AiUnavailableFailure();
  }
  return sanitizeAiRefs(decoded);
}

/// Never trust model output as canon: keep only known, bounded references.
List<Map<String, dynamic>> sanitizeAiRefs(Object? decoded) {
  if (decoded is! Map) return const [];
  final rawRefs = decoded['refs'];
  if (rawRefs is! List) return const [];

  final clean = <Map<String, dynamic>>[];
  for (final item in rawRefs.take(kAiMaxRefs)) {
    if (item is! Map) continue;
    final type = item['type'];
    if (type == 'ayah') {
      final value = item['value'];
      if (value is! String) continue;
      final match = RegExp(r'^(\d{1,3}):(\d{1,3})$').firstMatch(value);
      if (match == null) continue;
      final surah = int.tryParse(match.group(1)!);
      final ayah = int.tryParse(match.group(2)!);
      if (surah == null ||
          surah < 1 ||
          surah > 114 ||
          ayah == null ||
          ayah < 1 ||
          ayah > kAiMaxAyahNumber) {
        continue;
      }
      clean.add({'type': 'ayah', 'value': value});
    } else if (type == 'hadith') {
      final book = item['book'];
      final number = item['number'];
      if (book is! String ||
          !kAiHadithBooks.contains(book) ||
          number is! int ||
          number < 1 ||
          number > kAiMaxHadithNumber) {
        continue;
      }
      clean.add({'type': 'hadith', 'book': book, 'number': number});
    }
  }
  return clean;
}

/// Loose envelope used by Firebase structured output; semantics are still
/// enforced locally by [sanitizeAiRefs]. `additionalProperties` is omitted on
/// purpose: the Worker strips it before sending to Gemini, which only accepts a
/// subset of JSON Schema.
const Map<String, Object?> kRefsResponseJsonSchema = {
  'type': 'object',
  'properties': {
    'refs': {
      'type': 'array',
      'maxItems': kAiMaxRefs,
      'items': {
        'type': 'object',
        'properties': {
          'type': {
            'type': 'string',
            'enum': ['ayah', 'hadith'],
          },
          'value': {'type': 'string', 'maxLength': 32},
          'book': {'type': 'string', 'maxLength': 32},
          'number': {'type': 'integer'},
        },
      },
    },
  },
  'required': ['refs'],
};
