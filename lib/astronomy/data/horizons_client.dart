/// عميل مضيّق لـ NASA/JPL Horizons: يطلب موضع جرم واحد في لحظة محددة
/// ويقرأ أول صف RA/DEC من جدول $$SOE. أي فشل أو صيغة غير متوقعة يُعيد null،
/// ولا يُخترع موضع بديل. يُستخدم للتحقق الاختياري فقط؛ الحساب المحلي هو الأساس.
library;

import 'dart:async';

import 'package:http/http.dart' as http;

class HorizonsPosition {
  final String objectId;
  final String nameAr;
  final double raDeg;
  final double decDeg;
  final DateTime queriedAtUtc;
  final String sourceName;
  final String sourceUrl;

  const HorizonsPosition({
    required this.objectId,
    required this.nameAr,
    required this.raDeg,
    required this.decDeg,
    required this.queriedAtUtc,
    required this.sourceName,
    required this.sourceUrl,
  });
}

class HorizonsClient {
  HorizonsClient({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const String host = 'ssd.jpl.nasa.gov';
  static const String path = '/api/horizons.api';
  static const String sourceName = 'NASA/JPL Horizons API';

  static const Map<String, int> _months = {
    'Jan': 1,
    'Feb': 2,
    'Mar': 3,
    'Apr': 4,
    'May': 5,
    'Jun': 6,
    'Jul': 7,
    'Aug': 8,
    'Sep': 9,
    'Oct': 10,
    'Nov': 11,
    'Dec': 12,
  };

  static final RegExp _row = RegExp(
    r'^\s*(\d{4})-([A-Za-z]{3}|\d{2})-(\d{2})\s+(\d{2}):(\d{2})\s+([-+]?\d+(?:\.\d+)?)\s+([-+]?\d+(?:\.\d+)?)',
    multiLine: true,
  );

  /// [commandId] هو معرّف Horizons مثل '499' للمريخ أو '301' للقمر.
  Future<HorizonsPosition?> position({
    required String commandId,
    required String nameAr,
    required DateTime atUtc,
  }) async {
    final utc = atUtc.toUtc();
    final start = _formatUtc(utc);
    final stop = _formatUtc(utc.add(const Duration(minutes: 1)));
    final uri = Uri.https(host, path, {
      'format': 'text',
      'COMMAND': "'$commandId'",
      'OBJ_DATA': "'NO'",
      'MAKE_EPHEM': "'YES'",
      'EPHEM_TYPE': "'OBSERVER'",
      'CENTER': "'500@399'",
      'START_TIME': "'$start'",
      'STOP_TIME': "'$stop'",
      'STEP_SIZE': "'1 m'",
      'QUANTITIES': "'1'",
      'ANG_FORMAT': "'DEG'",
      'CAL_FORMAT': "'CAL'",
      'TIME_DIGITS': "'MINUTES'",
    });

    try {
      final response = await _client
          .get(uri)
          .timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) return null;
      return parse(
        body: response.body,
        objectId: commandId,
        nameAr: nameAr,
        queriedAtUtc: utc,
        sourceUrl: uri.toString(),
      );
    } on TimeoutException {
      return null;
    } on Object {
      // انقطاع الشبكة أو رد غير مفهوم: لا نخترع بيانات.
      return null;
    }
  }

  static String _formatUtc(DateTime utc) {
    final month = utc.month.toString().padLeft(2, '0');
    final day = utc.day.toString().padLeft(2, '0');
    final hour = utc.hour.toString().padLeft(2, '0');
    final minute = utc.minute.toString().padLeft(2, '0');
    return '${utc.year}-$month-$day $hour:$minute';
  }

  static HorizonsPosition? parse({
    required String body,
    required String objectId,
    required String nameAr,
    required DateTime queriedAtUtc,
    required String sourceUrl,
  }) {
    final start = body.indexOf(r'$$SOE');
    final end = body.indexOf(r'$$EOE', start < 0 ? 0 : start);
    if (start < 0 || end <= start) return null;
    final table = body.substring(start + 5, end);
    final match = _row.firstMatch(table);
    if (match == null) return null;
    final rawMonth = match.group(2)!;
    final month = int.tryParse(rawMonth) ?? _months[rawMonth];
    if (month == null) return null;
    final ra = double.tryParse(match.group(6)!);
    final dec = double.tryParse(match.group(7)!);
    if (ra == null ||
        dec == null ||
        ra < 0 ||
        ra >= 360 ||
        dec < -90 ||
        dec > 90) {
      return null;
    }
    return HorizonsPosition(
      objectId: objectId,
      nameAr: nameAr,
      raDeg: ra,
      decDeg: dec,
      queriedAtUtc: queriedAtUtc,
      sourceName: sourceName,
      sourceUrl: sourceUrl,
    );
  }
}
