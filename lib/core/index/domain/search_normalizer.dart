/// تطبيع النص العربي والإنجليزي لبحث محلي حتمي، بلا أي مكتبة خارجية.
///
/// القاعدة الذهبية: النص المعروض لا يُعدّل أبدًا. هذا الملف ينتج نسخة
/// موازية للمقارنة فقط (تُخزَّن في أعمدة FTS5 منفصلة عن النص الأصلي).
///
/// التطبيع هنا أوسع من `core/arabic.dart` في نقطتين محددتين: تصغير حروف
/// الإنجليزية وردّ الأرقام العربية إلى أرقام لاتينية، مع تطابق كامل في
/// توحيد الهمزات والألف والتاء المربوطة وإزالة التشكيل والتطويل.
library;

/// أدوات تطبيع وتقطيع استعلامات البحث.
final class SearchNormalizer {
  const SearchNormalizer._();

  /// أقصى عدد كلمات تؤخذ من استعلام واحد؛ يحمي الفهرس من استعلامات ضخمة.
  static const int maxQueryTokens = 12;

  static final RegExp _spaces = RegExp(r'\s+');

  /// فواصل الكلمات: المسافات وعلامات الترقيم العربية واللاتينية.
  static final RegExp _separators = RegExp(
    r'[\s\u060C\u061B\u061F\u066A-\u066D\u06D4.,:;!?/\\|()\[\]{}<>"\x27`*_=+&^%$#@~]+',
  );

  /// خريطة توحيد الحروف: الهمزات إلى ألف، والياء/الألف اللينة، والتاء المربوطة.
  static const Map<String, String> _letterMap = {
    'آ': 'ا',
    'أ': 'ا',
    'إ': 'ا',
    'ٱ': 'ا',
    'ء': 'ا',
    'ى': 'ي',
    'ئ': 'ي',
    'ی': 'ي',
    'ؤ': 'و',
    'ة': 'ه',
    'ۀ': 'ه',
    'ک': 'ك',
  };

  /// يزيل التشكيل والعلامات القرآنية والتطويل ويوحّد الحروف ويصغر الإنجليزية.
  static String normalize(String input) {
    if (input.isEmpty) return '';
    final out = StringBuffer();
    for (final rune in input.runes) {
      // حركات وعلامات ضبط (U+064B–U+065F، U+0670) وعلامات قرآنية (U+06D6–U+06ED).
      if ((rune >= 0x064B && rune <= 0x065F) ||
          rune == 0x0670 ||
          (rune >= 0x06D6 && rune <= 0x06ED) ||
          rune == 0x0640) {
        continue;
      }
      // أرقام عربية-هندية وممتدة إلى أرقام لاتينية.
      if (rune >= 0x0660 && rune <= 0x0669) {
        out.writeCharCode(0x30 + rune - 0x0660);
        continue;
      }
      if (rune >= 0x06F0 && rune <= 0x06F9) {
        out.writeCharCode(0x30 + rune - 0x06F0);
        continue;
      }
      final char = String.fromCharCode(rune);
      final mapped = _letterMap[char];
      if (mapped != null) {
        out.write(mapped);
        continue;
      }
      out.write(char.toLowerCase());
    }
    return out.toString().replaceAll(_spaces, ' ').trim();
  }

  /// كلمات الاستعلام بعد التطبيع، بلا تكرار، وبحد أقصى معلن.
  static List<String> tokens(String input) {
    final seen = <String>{};
    final tokens = <String>[];
    for (final raw in normalize(input).split(_separators)) {
      final token = raw.trim();
      if (token.isEmpty) continue;
      if (!seen.add(token)) continue;
      tokens.add(token);
      if (tokens.length >= maxQueryTokens) break;
    }
    return tokens;
  }

  /// تعبير FTS5 آمن: كل كلمة بين علامات اقتباس كبادئة، والربط بـ AND.
  ///
  /// هذا يمنع أي حقن في صياغة MATCH ويجعل البحث اللحظي يطابق البادئات.
  static String ftsMatchExpression(String input) {
    final list = tokens(input);
    if (list.isEmpty) return '';
    final parts = <String>[];
    for (final token in list) {
      final escaped = token.replaceAll('"', '""');
      parts.add('"$escaped"*');
    }
    return parts.join(' AND ');
  }

  /// هل يحتوي النص حروفًا عربية؟ (يُستخدم في اختبارات فصل اللغتين).
  static bool containsArabic(String input) =>
      RegExp(r'[\u0600-\u06FF]').hasMatch(input);

  /// هل يحتوي النص حروفًا لاتينية؟ (يُستخدم في اختبارات فصل اللغتين).
  static bool containsLatin(String input) =>
      RegExp(r'[A-Za-z]').hasMatch(input);
}
