import 'package:material_ui/material_ui.dart';

/// أدوات النص العربي: التطبيم للبحث، وتظليل النتائج.
///
/// القاعدة الذهبية هنا: **لا نعدّل النص الأصلي أبدًا**، نُنتج نسخة موازية
/// للمقارنة فقط. النص المعروض للمستخدم يبقى كما جاء من المصدر.
class ArabicText {
  static final RegExp _harakat = RegExp(r'[\u064B-\u065F\u0670\u06D6-\u06ED]');
  static final RegExp _tatweel = RegExp(r'\u0640');
  static final RegExp _whitespace = RegExp(r'\s+');

  /// يُنتج نصًا بنفس الطول الأصلي حتى نستطيع ربط فهارس البحث بالنص الأصلي.
  /// الحروف المحذوفة تُستبدل بـ \u0000 (لا يمكن أن تتطابق مع أي استعلام).
  static String normalizeAligned(String input) {
    final out = StringBuffer();
    for (final c in input.split('')) {
      if (_harakat.hasMatch(c) || _tatweel.hasMatch(c)) {
        out.write('\u0000');
        continue;
      }
      switch (c) {
        case 'آ':
        case 'أ':
        case 'إ':
        case 'ٱ':
        case 'ء':
          out.write('ا');
        case 'ى':
        case 'ئ':
          out.write('ي');
        case 'ؤ':
          out.write('و');
        case 'ة':
          out.write('ه');
        default:
          out.write(c.toLowerCase());
      }
    }
    return out.toString();
  }

  /// النص المستخدم فعليًا في المقارنة/الفهرسة.
  static String normalize(String input) =>
      normalizeAligned(input)
          .replaceAll('\u0000', '')
          .replaceAll(_whitespace, ' ')
          .trim();

  /// نسخة مضغوطة + خريطة من كل حرف إلى موضعه الأصلي، للتظليل الآمن.
  static ({String text, List<int> indices}) normalizeWithMap(String input) {
    final buf = StringBuffer();
    final indices = <int>[];
    var lastWasSpace = true; // يبدأ بـ true لتجاهل المسافات في البداية
    for (var i = 0; i < input.length; i++) {
      final c = normalizeAligned(input[i]);
      if (c == '\u0000') continue;
      if (_whitespace.hasMatch(c)) {
        if (lastWasSpace) continue;
        lastWasSpace = true;
      } else {
        lastWasSpace = false;
      }
      buf.write(c);
      indices.add(i);
    }
    // المسافة الطرفية الأخيرة تُحذف حتى تتطابق مع normalize()
    if (lastWasSpace && indices.isNotEmpty) {
      final s = buf.toString();
      return (
        text: s.substring(0, s.length - 1),
        indices: indices.sublist(0, indices.length - 1),
      );
    }
    return (text: buf.toString(), indices: indices);
  }

  /// يبني TextSpan مع تظليل كل تطابق، مع الحفاظ على النص الأصلي حرفيًا.
  static List<TextSpan> highlightSpans(
    String text,
    String query,
    TextStyle base,
    TextStyle highlight,
  ) {
    final q = normalize(query);
    if (q.isEmpty) return [TextSpan(text: text, style: base)];

    final info = normalizeWithMap(text);
    final spans = <TextSpan>[];
    var cursor = 0;
    var index = info.text.indexOf(q);
    while (index != -1 && index < info.indices.length) {
      final start = info.indices[index];
      final end = info.indices[index + q.length - 1] + 1;
      if (start > cursor) {
        spans.add(TextSpan(text: text.substring(cursor, start), style: base));
      }
      spans.add(TextSpan(text: text.substring(start, end), style: highlight));
      cursor = end;
      index = info.text.indexOf(q, index + q.length);
    }
    if (cursor < text.length) {
      spans.add(TextSpan(text: text.substring(cursor), style: base));
    }
    return spans;
  }

  /// لا نحاول فصل السند عن المتن آليًا: المصدر لا يوفّر حقلًا موثوقًا،
  /// وأي قصّ لغوي قد يؤدي إلى نسبة قول لغير قائله. يُعرض النص كاملًا كما ورد.
}
