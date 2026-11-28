/// سجل تشخيصي محلي لمهام التنزيل. لا يُرسل إلى أي خادم، ولا يحتوي على سر.
/// يُستخدم فقط عند تفعيل «وضع المطوّر» في شاشة التحميلات.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// نتيجة فحص خفيف للرابط عند فشل مهمة: نطلب الرأس دون اتباع إعادة التوجيه
/// لنرى رمز الاستجابة والوجهة، ثم نطلب أول بايت إن لزم لتمييز MP3 عن صفحة خطأ.
class DownloadProbe {
  const DownloadProbe({
    this.headStatus,
    this.getStatus,
    this.location,
    this.mp3Header,
    this.error,
  });

  final int? headStatus;
  final int? getStatus;
  final String? location;
  final bool? mp3Header;
  final String? error;

  Map<String, dynamic> toJson() => {
    if (headStatus != null) 'headStatus': headStatus,
    if (getStatus != null) 'getStatus': getStatus,
    if (location != null) 'location': location,
    if (mp3Header != null) 'mp3Header': mp3Header,
    if (error != null) 'error': error,
  };

  @override
  String toString() => jsonEncode(toJson());
}

/// فحص الرابط بنفس الإعدادات التي يستخدمها الاستماع المباشر (HTTPS فقط).
/// لا يغيّر هذا الفحص الملفات ولا يكتب شيئًا؛ هو للتشخيص فقط.
Future<DownloadProbe> probeDownloadUrl(String url) async {
  final uri = Uri.tryParse(url);
  if (uri == null || !uri.isAbsolute || uri.scheme != 'https') {
    return DownloadProbe(error: 'رابط غير مقبول');
  }
  final client = HttpClient();
  try {
    final headRequest = await client.headUrl(uri);
    headRequest.followRedirects = false;
    final head = await headRequest.close().timeout(const Duration(seconds: 12));
    final probe = DownloadProbe(
      headStatus: head.statusCode,
      location: head.headers.value(HttpHeaders.locationHeader),
    );
    await head.drain<List<int>>();
    final redirecting = head.statusCode >= 300 && head.statusCode < 400;
    final headUseless = head.statusCode == 403 || head.statusCode == 405;
    if (!redirecting && !headUseless) return probe;

    final getRequest = await client.getUrl(uri);
    getRequest.followRedirects = false;
    getRequest.headers.add(HttpHeaders.rangeHeader, 'bytes=0-0');
    final get = await getRequest.close().timeout(const Duration(seconds: 12));
    final chunks = await get.take(1).toList();
    final first = chunks.isEmpty ? const <int>[] : chunks.first;
    final isMp3 =
        (first.length >= 3 &&
                first[0] == 0x49 &&
                first[1] == 0x44 &&
                first[2] == 0x33) ||
            (first.length >= 2 &&
                first[0] == 0xFF &&
                (first[1] & 0xE0) == 0xE0);
    return DownloadProbe(
      headStatus: probe.headStatus,
      location: probe.location,
      getStatus: get.statusCode,
      mp3Header: isMp3,
    );
  } on SocketException catch (e) {
    return DownloadProbe(error: e.toString());
  } on HttpException catch (e) {
    return DownloadProbe(error: e.toString());
  } on TimeoutException catch (e) {
    return DownloadProbe(error: e.toString());
  } catch (e) {
    return DownloadProbe(error: e.toString());
  } finally {
    client.close(force: true);
  }
}

class DownloadDiagnostic {
  const DownloadDiagnostic({
    required this.taskId,
    required this.at,
    required this.status,
    this.exceptionType,
    this.httpCode,
    required this.url,
    this.location,
    required this.detail,
  });

  final String taskId;
  final DateTime at;
  final String status;
  final String? exceptionType;
  final int? httpCode;
  final String url;
  final String? location;
  final String detail;

  Map<String, Object?> toMap() => {
    'task_id': taskId,
    'at_ms': at.millisecondsSinceEpoch,
    'status': status,
    'exception_type': exceptionType,
    'http_code': httpCode,
    'url': url,
    'location': location,
    'detail': detail,
  };

  factory DownloadDiagnostic.fromMap(Map<String, Object?> m) =>
      DownloadDiagnostic(
        taskId: m['task_id'] as String? ?? '',
        at: DateTime.fromMillisecondsSinceEpoch(
          (m['at_ms'] as num?)?.toInt() ?? 0,
        ),
        status: m['status'] as String? ?? '',
        exceptionType: m['exception_type'] as String?,
        httpCode: (m['http_code'] as num?)?.toInt(),
        url: m['url'] as String? ?? '',
        location: m['location'] as String?,
        detail: m['detail'] as String? ?? '',
      );

  /// نص مختصر يعرض كل الحقول المطلوبة في وضع المطوّر.
  String get display => [
    at.toIso8601String(),
    status,
    if (exceptionType != null) 'type=$exceptionType',
    if (httpCode != null) 'HTTP=$httpCode',
    if (location != null) 'Location=$location',
    url,
    detail,
  ].join(' · ');
}
