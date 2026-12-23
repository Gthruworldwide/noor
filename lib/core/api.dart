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
