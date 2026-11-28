/// Pure data types returned by the local astronomy engine.
///
/// All angles are degrees unless the name says otherwise. Longitudes passed
/// *into* the engine are positive east; astronomia's west-positive convention
/// is confined to the implementations and never leaks into these models.
library;

/// Bodies the facade can locate.
///
/// The first seven are the classical naked-eye bodies used by the year-event
/// browser, the aspect search and the Worker whitelist. Uranus and Neptune are
/// included only because the existing "sky today" screen displays nine bodies;
/// they are telescopic and are excluded from every naked-eye event search via
/// [kClassicalBodies].
enum SkyBodyId {
  sun('sun', 'الشمس'),
  moon('moon', 'القمر'),
  mercury('mercury', 'عطارد'),
  venus('venus', 'الزهرة'),
  mars('mars', 'المريخ'),
  jupiter('jupiter', 'المشتري'),
  saturn('saturn', 'زحل'),
  uranus('uranus', 'أورانوس'),
  neptune('neptune', 'نبتون');

  const SkyBodyId(this.wireId, this.arabicName);

  final String wireId;
  final String arabicName;

  static SkyBodyId? fromWireId(String value) {
    for (final body in values) {
      if (body.wireId == value) return body;
    }
    return null;
  }
}

/// The seven classical bodies allowed in naked-eye aspect and event searches.
/// Telescopic bodies are deliberately not part of this list.
const List<SkyBodyId> kClassicalBodies = <SkyBodyId>[
  SkyBodyId.sun,
  SkyBodyId.moon,
  SkyBodyId.mercury,
  SkyBodyId.venus,
  SkyBodyId.mars,
  SkyBodyId.jupiter,
  SkyBodyId.saturn,
];

/// Geocentric apparent position, referred to the true equinox of date.
class GeocentricPosition {
  const GeocentricPosition({
    required this.body,
    required this.raDeg,
    required this.decDeg,
    required this.eclipticLongitudeDeg,
    required this.eclipticLatitudeDeg,
    required this.distanceKm,
  });

  final SkyBodyId body;
  final double raDeg;
  final double decDeg;
  final double eclipticLongitudeDeg;
  final double eclipticLatitudeDeg;
  final double distanceKm;

  double get raHours => (raDeg / 15) % 24;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'body': body.wireId,
    'raDeg': raDeg,
    'decDeg': decDeg,
    'eclipticLongitudeDeg': eclipticLongitudeDeg,
    'eclipticLatitudeDeg': eclipticLatitudeDeg,
    'distanceKm': distanceKm,
  };
}

/// Topocentric horizontal coordinates for one instant and one site.
class HorizontalPosition {
  const HorizontalPosition({
    required this.trueAltitudeDeg,
    required this.apparentAltitudeDeg,
    required this.azimuthDeg,
    required this.hourAngleDeg,
  });

  /// Geometric altitude before atmospheric refraction.
  final double trueAltitudeDeg;

  /// Altitude after Saemundsson refraction (clamped near the horizon).
  final double apparentAltitudeDeg;

  /// Compass bearing: north 0°, east 90°, south 180°, west 270°.
  final double azimuthDeg;

  final double hourAngleDeg;

  bool get isAboveHorizon => apparentAltitudeDeg > 0;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'trueAltitudeDeg': trueAltitudeDeg,
    'apparentAltitudeDeg': apparentAltitudeDeg,
    'azimuthDeg': azimuthDeg,
    'hourAngleDeg': hourAngleDeg,
  };
}

/// Moon illumination and phase state (Meeus ch. 48).
class MoonPhaseState {
  const MoonPhaseState({
    required this.illuminationFraction,
    required this.phaseAngleDeg,
    required this.signedElongationDeg,
    required this.ageDays,
    required this.nameAr,
    required this.isWaxing,
  });

  final double illuminationFraction;
  final double phaseAngleDeg;

  /// Moon longitude minus Sun longitude, wrapped to (-180, 180].
  /// Positive means the Moon is east of the Sun (waxing).
  final double signedElongationDeg;

  /// Days since the preceding new Moon, from the elongation difference.
  final double ageDays;
  final String nameAr;
  final bool isWaxing;

  double get illuminationPercent => illuminationFraction * 100;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'illuminationFraction': illuminationFraction,
    'illuminationPercent': illuminationPercent,
    'phaseAngleDeg': phaseAngleDeg,
    'signedElongationDeg': signedElongationDeg,
    'ageDays': ageDays,
    'nameAr': nameAr,
    'isWaxing': isWaxing,
  };
}

/// Rise / transit / set instants in UTC. `null` means the event does not
/// occur on that local date (circumpolar or never rises), not "unknown".
class RiseSetTimes {
  const RiseSetTimes({
    this.riseUtc,
    this.transitUtc,
    this.setUtc,
    required this.standardAltitudeDeg,
  });

  final DateTime? riseUtc;
  final DateTime? transitUtc;
  final DateTime? setUtc;
  final double standardAltitudeDeg;

  bool get doesNotOccur => riseUtc == null && setUtc == null;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'riseUtc': riseUtc?.toIso8601String(),
    'transitUtc': transitUtc?.toIso8601String(),
    'setUtc': setUtc?.toIso8601String(),
    'standardAltitudeDeg': standardAltitudeDeg,
  };
}

enum SeasonEventKind {
  marchEquinox('marchEquinox', 'الاعتدال الربيعي'),
  juneSolstice('juneSolstice', 'الانقلاب الصيفي'),
  septemberEquinox('septemberEquinox', 'الاعتدال الخريفي'),
  decemberSolstice('decemberSolstice', 'الانقلاب الشتوي');

  const SeasonEventKind(this.wireId, this.arabicName);

  final String wireId;
  final String arabicName;
}

class SeasonEvent {
  const SeasonEvent({required this.kind, required this.jde, required this.utc});

  final SeasonEventKind kind;
  final double jde;
  final DateTime utc;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'kind': kind.wireId,
    'jde': jde,
    'utc': utc.toIso8601String(),
  };
}

enum PlanetaryPhenomenonKind {
  inferiorConjunction('inferiorConjunction', 'اقتران سفلي'),
  superiorConjunction('superiorConjunction', 'اقتران علوي'),
  opposition('opposition', 'مقابلة'),
  conjunction('conjunction', 'اقتران'),
  greatestElongationEast('greatestElongationEast', 'أقصى استطالة شرقية'),
  greatestElongationWest('greatestElongationWest', 'أقصى استطالة غربية');

  const PlanetaryPhenomenonKind(this.wireId, this.arabicName);

  final String wireId;
  final String arabicName;
}

class PlanetaryPhenomenon {
  const PlanetaryPhenomenon({
    required this.body,
    required this.kind,
    required this.jde,
    required this.utc,
    this.elongationDeg,
  });

  final SkyBodyId body;
  final PlanetaryPhenomenonKind kind;
  final double jde;
  final DateTime utc;
  final double? elongationDeg;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'body': body.wireId,
    'kind': kind.wireId,
    'jde': jde,
    'utc': utc.toIso8601String(),
    'elongationDeg': elongationDeg,
  };
}

enum MoonPhaseEventKind {
  newMoon('newMoon', 'محاق'),
  firstQuarter('firstQuarter', 'الربع الأول'),
  fullMoon('fullMoon', 'بدر'),
  lastQuarter('lastQuarter', 'الربع الأخير');

  const MoonPhaseEventKind(this.wireId, this.arabicName);

  final String wireId;
  final String arabicName;
}

class MoonPhaseEvent {
  const MoonPhaseEvent({
    required this.kind,
    required this.jde,
    required this.utc,
  });

  final MoonPhaseEventKind kind;
  final double jde;
  final DateTime utc;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'kind': kind.wireId,
    'jde': jde,
    'utc': utc.toIso8601String(),
  };
}

/// Geometrical configuration found on a requested local date.
///
/// `measuredDeg` is the ecliptic-longitude difference for conjunction,
/// quadrature and opposition, or the angular elongation for greatest
/// elongation. `orbDeg` is the documented educational display window, not an
/// observational tolerance. No interpretive field exists by design.
enum SkyAspectKind {
  conjunction('conjunction', 'اقتران في خط الطول', 0),
  quadrature('quadrature', 'تربيع في خط الطول', 90),
  opposition('opposition', 'استقبال في خط الطول', 180),
  greatestElongation('greatestElongation', 'أقصى استطالة', -1);

  const SkyAspectKind(this.wireId, this.arabicName, this.targetDeg);

  final String wireId;
  final String arabicName;

  /// -1 means the aspect is a searched maximum, not a fixed longitude target.
  final int targetDeg;
}

class SkyAspect {
  const SkyAspect({
    required this.first,
    required this.second,
    required this.kind,
    required this.utc,
    required this.measuredDeg,
    required this.orbDeg,
  });

  final SkyBodyId first;
  final SkyBodyId second;
  final SkyAspectKind kind;
  final DateTime utc;
  final double measuredDeg;
  final double orbDeg;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'first': first.wireId,
    'second': second.wireId,
    'kind': kind.wireId,
    'utc': utc.toIso8601String(),
    'measuredDeg': measuredDeg,
    'orbDeg': orbDeg,
  };
}
