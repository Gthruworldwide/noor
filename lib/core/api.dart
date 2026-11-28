import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:http/http.dart' as http;

import 'failures.dart';

/// عميل HTTP واحد: مهلة واضحة، ترجمة أخطاء عربية، وضغط/تدفّق للملفات الكبيرة.
class ApiClient {
  ApiClient({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  static const Duration timeout = Duration(seconds: 30);

  Future<bool> hasInternet() async {
    try {
      final results = await Connectivity().checkConnectivity();
      return !results.contains(ConnectivityResult.none);
    } catch (_) {
      return true; // إن تعذّر الكشف، نترك الطلب نفسه يقرّر.
    }
  }

  Future<dynamic> getJson(String url, {Map<String, String>? headers}) async {
    if (!await hasInternet()) throw const NetworkFailure();
    try {
      final res = await _client
          .get(Uri.parse(url), headers: headers)
          .timeout(timeout);
      if (res.statusCode != 200) throw ServerFailure(res.statusCode);
      return jsonDecode(utf8.decode(res.bodyBytes));
    } on AppFailure {
      rethrow;
    } on SocketException {
      throw const NetworkFailure();
    } on HttpException {
      throw const NetworkFailure();
    } on TimeoutException {
      throw const NetworkFailure();
    } on FormatException {
      throw const ParseFailure();
    }
  }

  /// بثّ بايتات الملف مع طوله إن أرسل الخادم Content-Length.
  Future<({Stream<List<int>> stream, int? total})> streamBytes(
    String url,
  ) async {
    if (!await hasInternet()) throw const NetworkFailure();
    final request = http.Request('GET', Uri.parse(url));
    late final http.StreamedResponse res;
    try {
      res = await _client.send(request).timeout(timeout);
    } on SocketException {
      throw const NetworkFailure();
    } on TimeoutException {
      throw const NetworkFailure();
    }
    if (res.statusCode != 200) throw ServerFailure(res.statusCode);
    final len = res.headers['content-length'];
    return (stream: res.stream, total: len == null ? null : int.tryParse(len));
  }

  /// طلب HEAD خفيف لمعرفة حجم ملف قبل التحميل.
  Future<int?> contentLength(String url) async {
    if (!await hasInternet()) return null;
    try {
      final res = await _client.head(Uri.parse(url)).timeout(timeout);
      if (res.statusCode != 200) return null;
      final len = res.headers['content-length'];
      return len == null ? null : int.tryParse(len);
    } catch (_) {
      return null;
    }
  }

  /// يتكلم مع الخادم الوسيط فقط. لا توجد ترويسات سرية أو مفتاح API هنا؛
  /// مفتاح Gemini وترويسة `x-goog-api-key` موجودان على Cloudflare Worker فقط.
  Future<Map<String, dynamic>> aiRequest({
    required String endpoint,
    required String question,
    String mode = 'ask',
  }) async {
    final uri = Uri.tryParse(endpoint.trim());
    if (uri == null || !uri.isAbsolute || uri.scheme != 'https') {
      throw const MessageFailure(
        'عنوان خدمة الذكاء الاصطناعي غير صالح. استخدم رابط HTTPS.',
      );
    }
    if (!await hasInternet()) throw const NetworkFailure();

    final body = jsonEncode(<String, dynamic>{
      'question': question.trim(),
      if (mode == 'refs' || mode == 'astronomy') 'mode': mode,
    });

    late final http.Response res;
    try {
      res = await _client
          .post(
            uri,
            headers: const {'content-type': 'application/json; charset=utf-8'},
            body: body,
          )
          .timeout(const Duration(seconds: 50));
    } on SocketException {
      throw const NetworkFailure();
    } on TimeoutException {
      throw const TimeoutFailure();
    }

    if (res.statusCode == 503) throw const MissingEndpointFailure();
    if (res.statusCode == 504) throw const TimeoutFailure();
    if (res.statusCode == 429) {
      throw const MessageFailure(
        'وصلت للحد المسموح به من الطلبات. انتظر قليلًا وحاول مجددًا.',
      );
    }
    if (res.statusCode != 200) {
      throw MessageFailure(
        'تعذّر الحصول على إجابة من خدمة الذكاء الاصطناعي (${res.statusCode}).',
      );
    }

    try {
      return jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    } on FormatException {
      throw const ParseFailure();
    }
  }
}
