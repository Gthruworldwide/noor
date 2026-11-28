/// سجل محلي صغير لآخر أخطاء الطلبات. يُعرض في شاشة تشخيص مخفية،
/// ولا يُرسل إلى أي خادم. نخزّن نوع الاستثناء ورمز HTTP واسم المضيف فقط،
/// دون نص أسئلة المستخدم أو مسارات الملفات أو أي مفتاح أو سر.
library;

import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class RequestDiagnostic {
  const RequestDiagnostic({
    required this.at,
    required this.scope,
    required this.host,
    required this.exceptionType,
    this.httpCode,
  });

  final DateTime at;
  final String scope;
  final String host;
  final String exceptionType;
  final int? httpCode;

  Map<String, Object?> toJson() => {
    'at': at.toIso8601String(),
    'scope': scope,
    'host': host,
    'exceptionType': exceptionType,
    if (httpCode != null) 'httpCode': httpCode,
  };

  factory RequestDiagnostic.fromJson(Map<String, dynamic> json) =>
      RequestDiagnostic(
        at: DateTime.tryParse(json['at'] as String? ?? '') ?? DateTime.now(),
        scope: json['scope'] as String? ?? 'عام',
        host: json['host'] as String? ?? '',
        exceptionType: json['exceptionType'] as String? ?? 'Unknown',
        httpCode: (json['httpCode'] as num?)?.toInt(),
      );

  /// سطر واحد يكفي ليُبلَّغ عنه من الشاشة المخفية عند تعذّر الاتصال بالجهاز.
  String get display => [
    at.toIso8601String(),
    scope,
    'type=$exceptionType',
    if (httpCode != null) 'HTTP=$httpCode',
    'host=$host',
  ].join(' · ');
}

class RequestDiagnostics {
  RequestDiagnostics._();

  static const String storageKey = 'noor.request_diagnostics.v1';
  static const int maxEntries = 20;

  static List<RequestDiagnostic> _entries = const [];

  /// آخر الأخطاء، الأحدث أولًا. تُقرأ من التخزين المحلي عند كل فتح للشاشة،
  /// حتى تبقى متاحة بعد إعادة تشغيل التطبيق.
  static Future<List<RequestDiagnostic>> recent() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getStringList(storageKey) ?? const <String>[];
      _entries = raw
          .map((s) => jsonDecode(s) as Map<String, dynamic>)
          .map(RequestDiagnostic.fromJson)
          .take(maxEntries)
          .toList(growable: false);
    } catch (_) {
      // سجل التشخيص لا يجب أن يوقف أي ميزة أخرى.
    }
    return List.unmodifiable(_entries);
  }

  /// تسجيل متزامن للخطأ قبل ترجمته إلى رسالة عربية، مع حفظ خلفي.
  static void record({
    required String scope,
    required String url,
    required Object error,
    int? httpCode,
  }) {
    _add(
      scope: scope,
      url: url,
      exceptionType: error.runtimeType.toString(),
      httpCode: httpCode,
    );
  }

  /// نوع الاستثناء قد يصل كنص من مسار التنزيل؛ نُسجّله كما ورد دون تخمين.
  static void recordTyped({
    required String scope,
    required String url,
    required String exceptionType,
    int? httpCode,
  }) {
    _add(
      scope: scope,
      url: url,
      exceptionType: exceptionType,
      httpCode: httpCode,
    );
  }

  static void _add({
    required String scope,
    required String url,
    required String exceptionType,
    int? httpCode,
  }) {
    final entry = RequestDiagnostic(
      at: DateTime.now(),
      scope: scope,
      host: _hostOf(url),
      exceptionType: exceptionType,
      httpCode: httpCode,
    );
    _entries = [entry, ..._entries].take(maxEntries).toList(growable: false);
    unawaited(_persist());
  }

  static Future<void> clear() async {
    _entries = const [];
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(storageKey);
    } catch (_) {}
  }

  /// اسم المضيف فقط؛ لا نخزّن المسار ولا أي معاملات استعلام.
  static String hostOf(String url) => Uri.tryParse(url)?.host ?? 'محلي';

  static String _hostOf(String url) => hostOf(url);

  static Future<void> _persist() async {
    final snapshot = _entries
        .map((e) => jsonEncode(e.toJson()))
        .toList(growable: false);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(storageKey, snapshot);
    } catch (_) {}
  }
}
