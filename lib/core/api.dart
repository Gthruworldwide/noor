import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:http/http.dart' as http;

import 'failures.dart';
import 'request_diagnostics.dart';

/// عميل HTTP واحد: مهلة واضحة، ترجمة أخطاء عربية، وضغط/تدفّق للملفات الكبيرة.
/// كل خطأ يُسجَّل محليًا بنوع الاستثناء الحقيقي ورمز HTTP واسم المضيف.
class ApiClient {
  ApiClient({http.Client? client, this._internetProbe})
    : _client = client ?? http.Client();

  final http.Client _client;
  final Future<bool> Function()? _internetProbe;
  static const Duration timeout = Duration(seconds: 30);

  Future<bool> hasInternet() async {
    final probe = _internetProbe;
    if (probe != null) return probe();
    try {
      final results = await Connectivity().checkConnectivity();
      return !results.contains(ConnectivityResult.none);
    } catch (_) {
      return true; // إن تعذّر الكشف، نترك الطلب نفسه يقرّر.
    }
  }

  Future<dynamic> getJson(
    String url, {
    Map<String, String>? headers,
    String scope = 'طلب عام',
  }) async {
    if (!await hasInternet()) {
      _record(scope, url, const NetworkFailure());
      throw const NetworkFailure();
    }
    try {
      final res = await _client
          .get(Uri.parse(url), headers: headers)
          .timeout(timeout);
      if (res.statusCode != 200) {
        final failure = ServerFailure(res.statusCode);
        _record(scope, url, failure, httpCode: res.statusCode);
        throw failure;
      }
      return jsonDecode(utf8.decode(res.bodyBytes));
    } on AppFailure {
      rethrow;
    } on SocketException catch (e) {
      _record(scope, url, e);
      throw const SourceUnavailableFailure();
    } on HttpException catch (e) {
      _record(scope, url, e);
      throw const SourceUnavailableFailure();
    } on TimeoutException catch (e) {
      _record(scope, url, e);
      throw const SourceUnavailableFailure();
    } on FormatException catch (e) {
      _record(scope, url, e);
      throw const ParseFailure();
    } catch (e) {
      _record(scope, url, e);
      throw unexpectedFailure(e);
    }
  }

  /// بثّ بايتات الملف مع طوله إن أرسل الخادم Content-Length.
  Future<({Stream<List<int>> stream, int? total})> streamBytes(
    String url, {
    String scope = 'طلب عام',
  }) async {
    if (!await hasInternet()) {
      _record(scope, url, const NetworkFailure());
      throw const NetworkFailure();
    }
    final request = http.Request('GET', Uri.parse(url));
    late final http.StreamedResponse res;
    try {
      res = await _client.send(request).timeout(timeout);
    } on SocketException catch (e) {
      _record(scope, url, e);
      throw const SourceUnavailableFailure();
    } on TimeoutException catch (e) {
      _record(scope, url, e);
      throw const SourceUnavailableFailure();
    } catch (e) {
      _record(scope, url, e);
      throw unexpectedFailure(e);
    }
    if (res.statusCode != 200) {
      final failure = ServerFailure(res.statusCode);
      _record(scope, url, failure, httpCode: res.statusCode);
      throw failure;
    }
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
  /// مفاتيح المزوّدين وترويسات المصادقة موجودة على Cloudflare Worker فقط.
  /// `deviceId` معرّف عشوائي محلي لحدّ الإساءة، وليس هوية أو بيانات شخصية.
  Future<Map<String, dynamic>> aiRequest({
    required String endpoint,
    required String question,
    String mode = 'ask',
    String? deviceId,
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
    final headers = <String, String>{
      'content-type': 'application/json; charset=utf-8',
      if (deviceId != null && deviceId.isNotEmpty) 'X-Device-ID': deviceId,
    };

    late final http.Response res;
    try {
      res = await _client
          .post(uri, headers: headers, body: body)
          .timeout(const Duration(seconds: 50));
    } on SocketException catch (e) {
      _record('خدمة السؤال', endpoint, e);
      throw const SourceUnavailableFailure();
    } on TimeoutException catch (e) {
      _record('خدمة السؤال', endpoint, e);
      throw const TimeoutFailure();
    }

    Map<String, dynamic>? decoded;
    try {
      final parsed = jsonDecode(utf8.decode(res.bodyBytes));
      if (parsed is Map<String, dynamic>) decoded = parsed;
    } on FormatException {
      decoded = null;
    }
    final code = decoded?['code'];

    // رموز الخادم الوسيط تُقرأ من الجسم قبل ترجمة الحالة العامة.
    if (res.statusCode == 503) {
      if (code == 'AI_UNAVAILABLE') throw const AiUnavailableFailure();
      if (code == 'AI_NOT_CONFIGURED') throw const AiNotConfiguredFailure();
      throw const MissingEndpointFailure();
    }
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
    if (decoded == null) throw const ParseFailure();
    return decoded;
  }

  void _record(String scope, String url, Object error, {int? httpCode}) {
    RequestDiagnostics.record(
      scope: scope,
      url: url,
      error: error,
      httpCode: httpCode,
    );
    developer.log(
      '$scope · type=${error.runtimeType} · HTTP=$httpCode · '
      'host=${RequestDiagnostics.hostOf(url)}',
      name: 'NoorRequests',
      level: 1000,
    );
  }
}
