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
    final uri = _validatedAiEndpoint(endpoint);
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
    } on HandshakeException catch (e) {
      _record('خدمة السؤال', endpoint, e);
      throw const SourceUnavailableFailure();
    } on HttpException catch (e) {
      _record('خدمة السؤال', endpoint, e);
      throw const SourceUnavailableFailure();
    } on http.ClientException catch (e) {
      _record('خدمة السؤال', endpoint, e);
      throw const SourceUnavailableFailure();
    } on TimeoutException catch (e) {
      _record('خدمة السؤال', endpoint, e);
      throw const TimeoutFailure();
    } catch (e) {
      _record('خدمة السؤال', endpoint, e);
      throw unexpectedFailure(e);
    }

    Map<String, dynamic>? decoded;
    try {
      final parsed = jsonDecode(utf8.decode(res.bodyBytes));
      if (parsed is Map<String, dynamic>) decoded = parsed;
    } on FormatException {
      decoded = null;
    }
    final code = decoded?['code'];

    // لا نستنتج أبدًا أن عنوان التطبيق مفقود من استجابة HTTP.
    // MissingEndpointFailure يُطلق فقط قبل إرسال الطلب عندما تكون القيمة فارغة.
    if (res.statusCode != 200) {
      final failure = _mapAiHttpFailure(res.statusCode, code);
      _record('خدمة السؤال', endpoint, failure, httpCode: res.statusCode);
      throw failure;
    }
    if (decoded == null) {
      const failure = ParseFailure();
      _record('خدمة السؤال', endpoint, failure, httpCode: res.statusCode);
      throw failure;
    }
    return decoded;
  }

  /// Checks Worker reachability and provider configuration without calling an LLM.
  /// This is a deployment/configuration check, not a live provider/quota test.
  Future<void> aiHealthCheck({required String endpoint}) async {
    final baseUri = _validatedAiEndpoint(endpoint);
    final segments = baseUri.pathSegments
        .where((part) => part.isNotEmpty)
        .toList();
    if (segments.isNotEmpty && segments.last == 'ask') {
      segments[segments.length - 1] = 'health';
    } else {
      segments.add('health');
    }
    final healthUri = baseUri.replace(pathSegments: segments);

    if (!await hasInternet()) throw const NetworkFailure();

    late final http.Response response;
    try {
      response = await _client
          .get(healthUri)
          .timeout(const Duration(seconds: 10));
    } on SocketException catch (error) {
      _record('فحص خدمة السؤال', healthUri.toString(), error);
      throw const SourceUnavailableFailure();
    } on HandshakeException catch (error) {
      _record('فحص خدمة السؤال', healthUri.toString(), error);
      throw const SourceUnavailableFailure();
    } on HttpException catch (error) {
      _record('فحص خدمة السؤال', healthUri.toString(), error);
      throw const SourceUnavailableFailure();
    } on http.ClientException catch (error) {
      _record('فحص خدمة السؤال', healthUri.toString(), error);
      throw const SourceUnavailableFailure();
    } on TimeoutException catch (error) {
      _record('فحص خدمة السؤال', healthUri.toString(), error);
      throw const TimeoutFailure();
    } catch (error) {
      _record('فحص خدمة السؤال', healthUri.toString(), error);
      throw unexpectedFailure(error);
    }

    Map<String, dynamic>? payload;
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic>) payload = decoded;
    } on FormatException {
      payload = null;
    }

    if (response.statusCode != 200) {
      final failure = _mapAiHttpFailure(response.statusCode, payload?['code']);
      _record(
        'فحص خدمة السؤال',
        healthUri.toString(),
        failure,
        httpCode: response.statusCode,
      );
      throw failure;
    }
    if (payload?['status'] != 'ready') {
      const failure = ParseFailure();
      _record(
        'فحص خدمة السؤال',
        healthUri.toString(),
        failure,
        httpCode: response.statusCode,
      );
      throw failure;
    }
  }

  Uri _validatedAiEndpoint(String endpoint) {
    final uri = Uri.tryParse(endpoint.trim());
    if (uri == null ||
        !uri.isAbsolute ||
        uri.scheme.toLowerCase() != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasFragment ||
        uri.hasQuery) {
      throw const InvalidAiEndpointFailure();
    }
    return uri;
  }

  AppFailure _mapAiHttpFailure(int statusCode, Object? code) {
    switch (code) {
      case 'AI_NOT_CONFIGURED':
        return const AiNotConfiguredFailure();
      case 'AI_UNAVAILABLE':
        return const AiUnavailableFailure();
      case 'AI_RATE_LIMIT_UNAVAILABLE':
        return const AiRateLimitServiceFailure();
      case 'AI_REFERENCES_NOT_CONFIGURED':
        return const AiReferencesNotConfiguredFailure();
      case 'AI_GATEWAY_ERROR':
        return const AiGatewayFailure();
      case 'AI_RATE_LIMITED':
        return const AiRateLimitedFailure();
    }

    switch (statusCode) {
      case 400:
        return const MessageFailure(
          'تعذر قبول السؤال. راجع محتواه وحاول مجددًا.',
        );
      case 413:
        return const MessageFailure(
          'السؤال أطول من الحد المسموح. اختصره ثم حاول مجددًا.',
        );
      case 401:
      case 403:
        return const AiAccessDeniedFailure();
      case 404:
      case 405:
        return const AiEndpointNotFoundFailure();
      case 429:
        return const AiRateLimitedFailure();
      case 502:
        return const AiGatewayFailure();
      case 503:
        return const AiServiceUnavailableFailure();
      case 504:
        return const TimeoutFailure();
      default:
        return const AiServiceUnavailableFailure();
    }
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
