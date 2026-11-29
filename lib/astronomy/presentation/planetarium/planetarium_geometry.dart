/// هندسة إسقاط القبة السماوية على الشاشة.
///
/// الإسقاط أفقي (Zenithal): مركز اللوحة هو السمت (zenith)، وحافة اللوحة هي الأفق.
/// السمت 0° = شمال (أعلى الشاشة)، ويزداد باتجاه الشرق (إلى اليمين).
/// لا يحتوي هذا الملف على بيانات فلكية محضة؛ فهو يحول الإحداثيات فقط.
library;

import 'dart:math' as math;
import 'package:flutter/widgets.dart';

/// نتيجة إسقاط موضع إلى نقطة على اللوحة، أو null إذا كان تحت الأفق.
class DomePoint {
  const DomePoint(this.offset, this.altitudeDeg, this.azimuthDeg);
  final Offset offset;
  final double altitudeDeg;
  final double azimuthDeg;
}

/// يحول الارتفاع والسمت إلى نقطة على قبة العرض.
DomePoint? horizontalToDome({
  required double altitudeDeg,
  required double azimuthDeg,
  required Size size,
  required Offset center,
  required double radius,
}) {
  if (altitudeDeg <= 0 || radius <= 4) return null;
  final clamped = altitudeDeg.clamp(0.0, 90.0).toDouble();
  final distance = (90.0 - clamped) / 90.0 * radius;
  final angle = azimuthDeg * math.pi / 180.0;
  return DomePoint(
    center + Offset(math.sin(angle) * distance, -math.cos(angle) * distance),
    altitudeDeg,
    azimuthDeg,
  );
}

/// يحوّل نقطة شاشة إلى ارتفاع وسمت (عكس [horizontalToDome]).
({double altitudeDeg, double azimuthDeg})? domeToHorizontal({
  required Offset point,
  required Size size,
  required Offset center,
  required double radius,
}) {
  if (radius <= 4) return null;
  final dx = point.dx - center.dx;
  final dy = point.dy - center.dy;
  final dist = math.sqrt(dx * dx + dy * dy);
  if (dist > radius || dist < 1) return null;
  final altitude = 90.0 - (dist / radius) * 90.0;
  var azimuth = math.atan2(dx, -dy) * 180.0 / math.pi;
  while (azimuth < 0) {
    azimuth += 360;
  }
  while (azimuth >= 360) {
    azimuth -= 360;
  }
  return (altitudeDeg: altitude, azimuthDeg: azimuth);
}

/// تقطيع الاتجاهات الرئيسية والفرعية إلى نص وصفي سهل للمستخدم غير المتخصص.
enum SkyDirection {
  north,
  northEast,
  east,
  southEast,
  south,
  southWest,
  west,
  northWest,
}

enum SkyElevation { low, medium, high }

/// وصف اتجاهي بصري سهل من السمت والارتفاع (باللغة المختارة).
class SkyDirectionDescription {
  const SkyDirectionDescription({
    required this.direction,
    required this.elevation,
    required this.text,
  });
  final SkyDirection direction;
  final String elevation;
  final String text;
}

SkyDirection _directionFromAzimuth(double az) {
  if (az >= 337.5 || az < 22.5) return SkyDirection.north;
  if (az < 67.5) return SkyDirection.northEast;
  if (az < 112.5) return SkyDirection.east;
  if (az < 157.5) return SkyDirection.southEast;
  if (az < 202.5) return SkyDirection.south;
  if (az < 247.5) return SkyDirection.southWest;
  if (az < 292.5) return SkyDirection.west;
  return SkyDirection.northWest;
}

SkyElevation _elevationFromAltitude(double alt) {
  if (alt <= 15) return SkyElevation.low;
  if (alt <= 40) return SkyElevation.medium;
  return SkyElevation.high;
}

String _directionText(SkyDirection dir, bool isArabic) {
  if (isArabic) {
    switch (dir) {
      case SkyDirection.north:
        return 'الشمال';
      case SkyDirection.northEast:
        return 'الشمال الشرقي';
      case SkyDirection.east:
        return 'الشرق';
      case SkyDirection.southEast:
        return 'الجنوب الشرقي';
      case SkyDirection.south:
        return 'الجنوب';
      case SkyDirection.southWest:
        return 'الجنوب الغربي';
      case SkyDirection.west:
        return 'الغرب';
      case SkyDirection.northWest:
        return 'الشمال الغربي';
    }
  }
  switch (dir) {
    case SkyDirection.north:
      return 'the north';
    case SkyDirection.northEast:
      return 'the north-east';
    case SkyDirection.east:
      return 'the east';
    case SkyDirection.southEast:
      return 'the south-east';
    case SkyDirection.south:
      return 'the south';
    case SkyDirection.southWest:
      return 'the south-west';
    case SkyDirection.west:
      return 'the west';
    case SkyDirection.northWest:
      return 'the north-west';
  }
}

String _elevationText(SkyElevation elevation, bool isArabic) {
  if (isArabic) {
    switch (elevation) {
      case SkyElevation.low:
        return 'منخفض قرب الأفق';
      case SkyElevation.medium:
        return 'بارتفاع متوسط فوق الأفق';
      case SkyElevation.high:
        return 'مرتفع في السماء';
    }
  }
  switch (elevation) {
    case SkyElevation.low:
      return 'low near the horizon';
    case SkyElevation.medium:
      return 'at medium elevation above the horizon';
    case SkyElevation.high:
      return 'high in the sky';
  }
}

/// يترجم السمت والارتفاع إلى وصف اتجاهي بسيط غير متخصص.
SkyDirectionDescription describeDirection({
  required double azimuthDeg,
  required double altitudeDeg,
  required bool isArabic,
}) {
  final dir = _directionFromAzimuth(wrapDegrees360(azimuthDeg));
  final elevation = _elevationFromAltitude(altitudeDeg);
  final eText = _elevationText(elevation, isArabic);
  final dText = _directionText(dir, isArabic);
  final text = isArabic
      ? 'انظر نحو $dText، $eText.'
      : 'Look toward $dText, $eText.';
  return SkyDirectionDescription(
    direction: dir,
    elevation: eText,
    text: text,
  );
}

/// يلتفّ بالدرجات إلى المدى [0, 360).
double wrapDegrees360(double value) {
  var v = value % 360.0;
  while (v < 0) {
    v += 360.0;
  }
  return v;
}

/// ميل دائرة الكسوف بالدرجات، تقريب Meeus (الفصل 22)⁲.
double eclipticObliquityDeg(DateTime utc) {
  final jd = _julianDay(utc);
  final t = (jd - 2451545.0) / 365250.0; // قرون من J2000
  final arcsec = 23.0 * 3600 +
      26.0 * 60 +
      21.448 -
      46.815 * t -
      0.00059 * t * t +
      0.001813 * t * t * t;
  return arcsec / 3600.0;
}

double _julianDay(DateTime utc) {
  // Meeus eq. 7.1.
  final y = utc.year;
  final m = utc.month;
  final d = utc.day.toDouble() +
      utc.hour / 24.0 +
      utc.minute / 1440.0 +
      utc.second / 86400.0 +
      utc.millisecond / 86400000.0;
  final yAdj = m <= 2 ? y - 1 : y;
  final mAdj = m <= 2 ? m + 12 : m;
  return yAdj.toDouble() +
      d / 365.25 +
      mAdj.toDouble() / 12.0 -
      0.5 +
      1720994.5 +
      (yAdj / 400.0).floor() -
      (yAdj / 100.0).floor() +
      (yAdj / 4.0).floor();
}

/// نقاط قوس الكسوف (ecliptic) بعرض سماوي صفر بين خطي عرض متجاورين.
List<({double raDeg, double decDeg, double eclLonDeg})> eclipticPoints({
  required double startDeg,
  required double endDeg,
  required double stepDeg,
  required double obliquityDeg,
}) {
  final eps = obliquityDeg * math.pi / 180.0;
  final result = <({double raDeg, double decDeg, double eclLonDeg})>[];
  var l = wrapDegrees360(startDeg);
  for (var i = 0; i <= 360; i += stepDeg.round()) {
    final lr = l * math.pi / 180.0;
    final sinL = math.sin(lr);
    final cosL = math.cos(lr);
    final ra = math.atan2(sinL * math.cos(eps), cosL);
    final dec = math.asin(sinL * math.sin(eps));
    result.add((
      raDeg: ra * 180.0 / math.pi,
      decDeg: dec * 180.0 / math.pi,
      eclLonDeg: l,
    ));
    l = wrapDegrees360(l + stepDeg);
  }
  return result;
}
