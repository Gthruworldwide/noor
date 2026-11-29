/// حالة القبة السماوية: الوقت، الأجرام، الكوكبات، التحويل، والبوصلة الحية.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../models/sky_models.dart';
import 'celestial_body_model.dart';
import 'constellation_layer.dart';
import 'touch_handler.dart';

/// يُعيد مواضع الأجرام في لحظة محلية (يُحقنه المستودع/المحرك).
typedef PlanetariumPositionsAt = List<SkyPosition> Function(DateTime atLocal);

/// يُعيد معلومات طور القمر في لحظة محلية.
typedef PlanetariumMoonAt = MoonPhaseInfo Function(DateTime atLocal);

/// وحدة تحكم مستقلة بلا واجهة، قابلة للاختبار مباشرة.
class PlanetariumController extends ChangeNotifier {
  PlanetariumController({
    required this.positionsAt,
    required this.moonAt,
    required this.latitude,
    required this.longitude,
    DateTime? initialTime,
  }) : shownTime = initialTime ?? DateTime.now() {
    baseTime = shownTime;
    _positions = positionsAt(shownTime);
    _moon = moonAt(shownTime);
    _bodies = bodiesFromPositions(_positions);
  }

  final PlanetariumPositionsAt positionsAt;
  final PlanetariumMoonAt moonAt;
  final double latitude;
  final double longitude;

  late DateTime baseTime;
  DateTime shownTime;
  late List<SkyPosition> _positions;
  late MoonPhaseInfo _moon;
  late List<CelestialBody> _bodies;

  List<ConstellationData> constellations = const <ConstellationData>[];
  DomeTransform transform = const DomeTransform();
  double? heading;
  bool liveOrientation = false;
  String? selectedBodyId;
  String? scrubError;
  bool constellationsLoaded = false;

  List<CelestialBody> get bodies => _bodies;
  MoonPhaseInfo get moon => _moon;
  List<SkyPosition> get positions => _positions;

  double get sunAltitudeDeg =>
      _positions
          .where((p) => p.id == 'sun')
          .map((p) => p.altitudeDeg ?? -90.0)
          .firstOrNull ??
      -90.0;

  int get offsetMinutes => shownTime.difference(baseTime).inMinutes;

  /// يحمل بيانات الكوكبات من الأصول المحلية مرة واحدة.
  Future<void> loadConstellations() async {
    if (constellationsLoaded) return;
    try {
      constellations = await ConstellationCatalogLoader.load();
    } on Object {
      constellations = const <ConstellationData>[];
    }
    constellationsLoaded = true;
    notifyListeners();
  }

  /// يغيّر الوقت ويعيد حساب المواضع وطور القمر من المحرك.
  void setTime(DateTime time, {bool updateBase = false}) {
    try {
      final next = positionsAt(time);
      final nextMoon = moonAt(time);
      shownTime = time;
      if (updateBase) baseTime = time;
      _positions = next;
      _moon = nextMoon;
      _bodies = bodiesFromPositions(next);
      scrubError = null;
    } on Object {
      scrubError = 'تعذّر حساب المواضع لهذا الوقت؛ عُرضت اللقطة السابقة.';
    }
    notifyListeners();
  }

  /// يعود إلى الوقت الفعلي الحالي ويجعله أساس التحريك.
  void resetNow() {
    final now = DateTime.now();
    setTime(now, updateBase: true);
  }

  /// يطبّق تحويل سحب/تكبير من إيماءة اللمس.
  void applyGesture(DomeGesture gesture) {
    transform = DomeTransform(
      translation: gesture.translation,
      scale: gesture.scale,
    );
    notifyListeners();
  }

  /// يحدّث اتجاه البوصلة الحية.
  void setHeading(double? value) {
    heading = value;
    notifyListeners();
  }

  /// يفعّل أو يوقف التوجيه الحي.
  void setLiveOrientation(bool enabled) {
    liveOrientation = enabled;
    if (!enabled) heading = null;
    notifyListeners();
  }

  void selectBody(String id) {
    selectedBodyId = id;
    notifyListeners();
  }
}
