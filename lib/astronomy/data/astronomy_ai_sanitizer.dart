/// حماية رقمية لشرح النموذج الفلكي.
///
/// القاعدة: التطبيق لا يعرض من نص النموذج إلا الجمل التي كل أرقامها وتواريخها
/// موجودة فعلًا في جدول نتائج الأدوات. أي جملة تحتوي رقمًا أو تاريخًا غير
/// مطابق تُحذف ويُعرض تنبيه صغير. لا يعدّل هذا الملف الأرقام ولا يعيد كتابتها.
library;

/// التنبيه الذي يظهر فقط عندما حُذفت جملة غير مطابقة.
const String kAstroSanitizerWarning =
    'تم حذف أرقام أو تواريخ لم تأتِ من جدول الحساب.';

class SanitizedExplanation {
  const SanitizedExplanation({
    required this.text,
    required this.removedSentences,
  });

  final String text;
  final int removedSentences;
  bool get wasModified => removedSentences > 0;
}

final RegExp _datePattern = RegExp(
  r'\d{4}-\d{2}-\d{2}(?:[T ]\d{2}:\d{2}(?::\d{2}(?:\.\d+)?)?(?:Z|[+-]\d{2}:?\d{2})?)?',
);
final RegExp _numberPattern = RegExp(r'-?\d+(?:[.,]\d+)*%?');

String normalizeAstroDigits(String value) {
  const arabicIndic = '٠١٢٣٤٥٦٧٨٩';
  const extendedArabicIndic = '۰۱۲۳۴۵۶۷۸۹';
  const latin = '0123456789';
  final buffer = StringBuffer();
  for (final codeUnit in value.codeUnits) {
    final char = String.fromCharCode(codeUnit);
    final arabicIndex = arabicIndic.indexOf(char);
    final extendedIndex = extendedArabicIndic.indexOf(char);
    if (arabicIndex >= 0) {
      buffer.write(latin[arabicIndex]);
    } else if (extendedIndex >= 0) {
      buffer.write(latin[extendedIndex]);
    } else if (char == '٫') {
      buffer.write('.');
    } else {
      buffer.write(char);
    }
  }
  return buffer.toString();
}

double? _parseNumber(String token) {
  var cleaned = token.replaceAll('%', '').replaceAll(',', '.');
  if (cleaned == '-' || cleaned == '.') return null;
  return double.tryParse(cleaned);
}

/// تُجمع الأرقام من القيم العددية في `raw` فقط. النصوص (بما فيها نصوص
/// lookup_reference والملاحظات) ليست أرقامًا محسوبة، فلا تُسمح بتمرير أي رقم.
void _collectNumbers(Object? value, Set<double> output) {
  if (value is num) {
    output.add(value.toDouble());
    return;
  }
  if (value is Map) {
    // أسماء المفاتيح ليست قيمًا محسوبة.
    for (final entry in value.entries) {
      _collectNumbers(entry.value, output);
    }
    return;
  }
  if (value is Iterable) {
    for (final item in value) {
      _collectNumbers(item, output);
    }
  }
}

void _collectDates(Object? value, Set<String> full, Set<String> days) {
  if (value is String) {
    final normalized = normalizeAstroDigits(value).replaceAll(' ', 'T');
    for (final match in _datePattern.allMatches(normalized)) {
      final date = match.group(0)!;
      full.add(date);
      days.add(date.substring(0, 10));
    }
    return;
  }
  if (value is Map) {
    for (final entry in value.entries) {
      _collectDates(entry.value, full, days);
    }
    return;
  }
  if (value is Iterable) {
    for (final item in value) {
      _collectDates(item, full, days);
    }
  }
}

bool _numberMatches(double value, Set<double> allowed) {
  for (final candidate in allowed) {
    final tolerance = candidate == 0
        ? 1e-9
        : (candidate.abs() * 1e-6).clamp(1e-9, 1.0);
    if ((value - candidate).abs() <= tolerance) return true;
  }
  return false;
}

bool _dateMatches(String token, Set<String> full, Set<String> days) {
  if (full.contains(token)) return true;
  if (token.length == 10) return days.contains(token);
  return days.contains(token.substring(0, 10));
}

bool _sentenceIsVerified(
  String sentence,
  Set<double> allowedNumbers,
  Set<String> allowedDates,
  Set<String> allowedDays,
) {
  final normalized = normalizeAstroDigits(sentence).replaceAll(' ', 'T');
  // نتحقق من التواريخ أولًا كي لا تُحتسب أرقام السنة والشهر واليوم منفردة.
  final dates = <String>[];
  var masked = normalized;
  final matches = _datePattern.allMatches(normalized).toList();
  for (var i = matches.length - 1; i >= 0; i--) {
    final match = matches[i];
    final token = match.group(0)!;
    dates.add(token);
    // لا تكتب أرقامًا في البديل وإلا عُدّت رقمًا جديدًا في الشرح.
    masked = masked.replaceRange(
      match.start,
      match.end,
      '\u0001DATEDATE\u0001',
    );
  }
  if (dates.any((date) => !_dateMatches(date, allowedDates, allowedDays))) {
    return false;
  }
  for (final match in _numberPattern.allMatches(masked)) {
    final parsed = _parseNumber(match.group(0)!);
    if (parsed == null || !_numberMatches(parsed, allowedNumbers)) return false;
  }
  return true;
}

/// يفصل النموذج إلى جمل ويحذف كل جملة تحتوي رقمًا أو تاريخًا غير موثّق.
SanitizedExplanation sanitizeAstronomyExplanation(
  String explanation,
  List<Map<String, dynamic>> toolRows,
) {
  final allowedNumbers = <double>{};
  final allowedDates = <String>{};
  final allowedDays = <String>{};
  for (final row in toolRows) {
    // المعاملات مدخلات النموذج؛ لا تُستخدم لإجازة رقم في الشرح.
    _collectNumbers(row['raw'], allowedNumbers);
    _collectDates(row['raw'], allowedDates, allowedDays);
  }

  final kept = <String>[];
  var removed = 0;
  final normalizedExplanation = normalizeAstroDigits(explanation.trim());
  final sentences = normalizedExplanation.split(RegExp(r'(?<=[.!؟؛\n])'));
  for (final rawSentence in sentences) {
    final sentence = rawSentence.trim();
    if (sentence.isEmpty) continue;
    if (_sentenceIsVerified(
      sentence,
      allowedNumbers,
      allowedDates,
      allowedDays,
    )) {
      kept.add(sentence);
    } else {
      removed += 1;
    }
  }
  return SanitizedExplanation(text: kept.join('\n'), removedSentences: removed);
}
