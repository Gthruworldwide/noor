/// The unified catalogue of executable formulas.
///
/// Every entry here is a [Formula] with a published reference and a real Dart
/// implementation. The same list feeds `FormulaRegistry`, the generated
/// `FORMULAS.md` / `formulas.json` files, and the Cloudflare Worker tool list.
library;

import 'approved_proposals.dart';
import 'astronomy/aspects.dart';
import 'egypt/civil_calendar.dart';
import 'egypt/sirius.dart';
import 'egypt/sothic.dart';
import 'formula.dart';
import 'islamic/qibla.dart';
import 'numerics/kepler.dart';
import 'numerics/kepler_series.dart';

const String _meeus = 'Meeus, Astronomical Algorithms, 2nd ed.';
const String _aeUrl = 'https://github.com/cosinekitty/astronomy#readme';
const String _egyptUrl = 'https://en.wikipedia.org/wiki/Egyptian_calendar';
const String _sothicUrl = 'https://en.wikipedia.org/wiki/Sothic_cycle';
const String _qiblaUrl = 'https://en.wikipedia.org/wiki/Qibla';
const String _siriusUrl = 'https://promenade.imcce.fr/en/pages6/724.html';
const String _elongationUrl =
    'https://en.wikipedia.org/wiki/Elongation_(astronomy)';

double _wrapSigned(double degrees) {
  final wrapped = ((degrees + 180) % 360 + 360) % 360 - 180;
  return wrapped == -0.0 ? 0 : wrapped;
}

double _number(Map<String, num> inputs, String key) {
  final value = inputs[key];
  if (value == null) {
    throw ArgumentError('Missing required input: $key');
  }
  return value.toDouble();
}

/// All registered formulas, sorted by id within each field.
final List<Formula> kFormulaCatalog = <Formula>[
  Formula(
    id: 'astronomy.angular_separation',
    nameAr: 'البعد الزاوي بين موضعين استوائيين',
    nameEn: 'Angular separation of two equatorial places',
    field: 'astronomy',
    equation: 'cos(theta) = sin(d1)sin(d2) + cos(d1)cos(d2)cos(a1-a2)',
    inputs: <FormulaInput>[
      const FormulaInput(
        id: 'ra1Deg',
        nameAr: 'المطلع المستقيم 1',
        nameEn: 'Right ascension 1',
        unit: 'deg',
        range: '0..360',
      ),
      const FormulaInput(
        id: 'dec1Deg',
        nameAr: 'الميل 1',
        nameEn: 'Declination 1',
        unit: 'deg',
        range: '-90..90',
      ),
      const FormulaInput(
        id: 'ra2Deg',
        nameAr: 'المطلع المستقيم 2',
        nameEn: 'Right ascension 2',
        unit: 'deg',
        range: '0..360',
      ),
      const FormulaInput(
        id: 'dec2Deg',
        nameAr: 'الميل 2',
        nameEn: 'Declination 2',
        unit: 'deg',
        range: '-90..90',
      ),
    ],
    outputs: const <FormulaOutput>[
      FormulaOutput(
        id: 'separationDeg',
        nameAr: 'البعد الزاوي',
        nameEn: 'Separation',
        unit: 'deg',
      ),
    ],
    reference: '$_meeus ch. 16 (spherical trigonometry); $_aeUrl',
    expectedAccuracy:
        'About 1e-10 deg of double rounding; coordinates limit physics.',
    status: FormulaStatus.verified,
    errorBound: 1e-10,
    errorBoundUnit: 'deg',
    validityRange: 'ra 0..360 deg; dec -90..90 deg; finite doubles',
    method: FormulaMethod.analytic,
    kind: FormulaKind.math,
    derivation: 'Spherical cosine law; arccos clamped to [-1, 1].',
    measuredError: 1e-12,
    evaluate: (inputs) => <String, num>{
      'separationDeg': angularSeparationDeg(
        _number(inputs, 'ra1Deg'),
        _number(inputs, 'dec1Deg'),
        _number(inputs, 'ra2Deg'),
        _number(inputs, 'dec2Deg'),
      ),
    },
  ),
  Formula(
    id: 'astronomy.longitude_aspect',
    nameAr: 'وضع هندسي في خط الطول الإكليلي',
    nameEn: 'Geocentric ecliptic-longitude aspect',
    field: 'astronomy',
    equation:
        'residual = wrapSigned(lambda1 - lambda2 - target); '
        'orb = 5 deg (0/180), 3 deg (90/270)',
    inputs: <FormulaInput>[
      const FormulaInput(
        id: 'lambda1Deg',
        nameAr: 'طول الجرم 1',
        nameEn: 'Longitude 1',
        unit: 'deg',
        range: '0..360',
      ),
      const FormulaInput(
        id: 'lambda2Deg',
        nameAr: 'طول الجرم 2',
        nameEn: 'Longitude 2',
        unit: 'deg',
        range: '0..360',
      ),
      const FormulaInput(
        id: 'targetDeg',
        nameAr: 'الزاوية المستهدفة',
        nameEn: 'Target angle',
        unit: 'deg',
        range: '0, 90, 180, 270',
      ),
    ],
    outputs: const <FormulaOutput>[
      FormulaOutput(
        id: 'residualDeg',
        nameAr: 'الفارق الموقّع',
        nameEn: 'Signed residual',
        unit: 'deg',
      ),
      FormulaOutput(
        id: 'orbDeg',
        nameAr: 'نطاق العرض التعليمي',
        nameEn: 'Display orb',
        unit: 'deg',
      ),
      FormulaOutput(
        id: 'withinOrb',
        nameAr: 'داخل النطاق (1/0)',
        nameEn: 'Within orb (1/0)',
        unit: 'boolean',
      ),
    ],
    reference:
        '$_meeus ch. 25, 32-33, 36; educational orbs in docs/ASTRONOMY.md',
    expectedAccuracy:
        'Exact arithmetic; ephemeris and orbs are documented separately.',
    status: FormulaStatus.verified,
    errorBound: 1e-10,
    errorBoundUnit: 'deg',
    validityRange: 'longitudes 0..360 deg; target in {0, 90, 180, 270}',
    method: FormulaMethod.analytic,
    kind: FormulaKind.math,
    derivation:
        'Signed wrap of the longitude difference; fixed educational orbs.',
    measuredError: 0,
    evaluate: (inputs) {
      final target = _number(inputs, 'targetDeg');
      if (!<double>[0, 90, 180, 270].contains(target)) {
        throw ArgumentError.value(target, 'targetDeg', 'Use 0, 90, 180 or 270');
      }
      final residual = _wrapSigned(
        _number(inputs, 'lambda1Deg') - _number(inputs, 'lambda2Deg') - target,
      );
      final orb = target == 90 || target == 270
          ? quadratureOrbDeg
          : (target == 0 ? conjunctionOrbDeg : oppositionOrbDeg);
      return <String, num>{
        'residualDeg': residual,
        'orbDeg': orb,
        'withinOrb': residual.abs() <= orb ? 1 : 0,
      };
    },
  ),
  Formula(
    id: 'astronomy.parabolic_peak',
    nameAr: 'قمة تقديرية لثلاث عيّنات متساوية التباعد',
    nameEn: 'Three-sample parabolic peak',
    field: 'astronomy',
    equation:
        'offset = 0.5*(y1-y3)/(y1-2*y2+y3); '
        'peak = y2 - 0.25*(y1-y3)*offset',
    inputs: <FormulaInput>[
      const FormulaInput(
        id: 'left',
        nameAr: 'العينة اليسرى',
        nameEn: 'Left sample',
        unit: 'deg',
        range: 'finite',
      ),
      const FormulaInput(
        id: 'middle',
        nameAr: 'العينة الوسطى',
        nameEn: 'Middle sample',
        unit: 'deg',
        range: 'finite',
      ),
      const FormulaInput(
        id: 'right',
        nameAr: 'العينة اليمنى',
        nameEn: 'Right sample',
        unit: 'deg',
        range: 'finite',
      ),
    ],
    outputs: const <FormulaOutput>[
      FormulaOutput(
        id: 'offset',
        nameAr: 'الإزاحة بوحدة العينة',
        nameEn: 'Offset in sample units',
        unit: 'samples',
      ),
      FormulaOutput(
        id: 'value',
        nameAr: 'قيمة القمة',
        nameEn: 'Peak value',
        unit: 'deg',
      ),
    ],
    reference: '$_meeus ch. 3 (interpolation), three-point parabolic fit',
    expectedAccuracy: 'Quadratic on a smooth local maximum; flat triples fall back to middle.',
    status: FormulaStatus.verified,
    errorBound: 1e-9,
    errorBoundUnit: 'deg',
    validityRange: 'three finite, equally spaced samples with a concave triple',
    method: FormulaMethod.approximate,
    kind: FormulaKind.math,
    derivation:
        'Three-point Lagrange parabola; flat triples fall back to the middle.',
    measuredError: 0,
    evaluate: (inputs) {
      final peak = parabolicPeak(
        _number(inputs, 'left'),
        _number(inputs, 'middle'),
        _number(inputs, 'right'),
      );
      return <String, num>{'offset': peak.offset, 'value': peak.value};
    },
  ),
  Formula(
    id: 'astronomy.greatest_elongation',
    nameAr: 'أقصى استطالة لكوكب داخلي (نموذج دائري)',
    nameEn: 'Inferior-planet greatest elongation (circular model)',
    field: 'astronomy',
    equation:
        'sin(E) = a_inner/a_earth; E = asin(a_inner/a_earth); '
        'orb = greatestElongationOrbDeg',
    inputs: <FormulaInput>[
      const FormulaInput(
        id: 'inferiorOrbitAu',
        nameAr: 'نصف محور الكوكب الداخلي',
        nameEn: 'Inferior orbit radius',
        unit: 'AU',
        range: '0 < a_inner < a_earth',
      ),
      const FormulaInput(
        id: 'earthOrbitAu',
        nameAr: 'نصف محور الأرض',
        nameEn: 'Earth orbit radius',
        unit: 'AU',
        range: '> 0 (default 1)',
      ),
    ],
    outputs: const <FormulaOutput>[
      FormulaOutput(
        id: 'elongationDeg',
        nameAr: 'الاستطالة العظمى',
        nameEn: 'Greatest elongation',
        unit: 'deg',
      ),
      FormulaOutput(
        id: 'orbDeg',
        nameAr: 'نطاق العرض التعليمي',
        nameEn: 'Display orb',
        unit: 'deg',
      ),
    ],
    reference: '$_elongationUrl (tangent-line derivation); $_meeus ch. 36',
    expectedAccuracy: 'Circular coplanar estimate; observed Mercury 18..28 deg, Venus 45..47 deg.',
    status: FormulaStatus.experimental,
    errorBound: 5,
    errorBoundUnit: 'deg',
    validityRange: '0 < a_inner < a_earth; coplanar circular approximation',
    method: FormulaMethod.approximate,
    kind: FormulaKind.empirical,
    derivation: 'Tangent-line construction on circular coplanar orbits.',
    evaluate: (inputs) => <String, num>{
      'elongationDeg': circularGreatestElongationDeg(
        inferiorOrbitAu: _number(inputs, 'inferiorOrbitAu'),
        earthOrbitAu: inputs.containsKey('earthOrbitAu')
            ? _number(inputs, 'earthOrbitAu')
            : 1,
      ),
      'orbDeg': greatestElongationOrbDeg,
    },
  ),
  Formula(
    id: 'astronomy.synodic_period',
    nameAr: 'الدورة الاقترانية من فترتين فلكيتين',
    nameEn: 'Synodic period from two sidereal periods',
    field: 'astronomy',
    equation: 'T_syn = 1/|1/T_planet - 1/T_earth|',
    inputs: <FormulaInput>[
      const FormulaInput(
        id: 'planetPeriodDays',
        nameAr: 'الفترة المدارية للكوكب',
        nameEn: 'Planet sidereal period',
        unit: 'day',
        range: '> 0',
      ),
      const FormulaInput(
        id: 'earthPeriodDays',
        nameAr: 'الفترة المدارية للأرض',
        nameEn: 'Earth sidereal period',
        unit: 'day',
        range: '> 0 (default 365.256363)',
      ),
    ],
    outputs: const <FormulaOutput>[
      FormulaOutput(
        id: 'synodicPeriodDays',
        nameAr: 'الدورة الاقترانية',
        nameEn: 'Synodic period',
        unit: 'day',
      ),
    ],
    reference: '$_elongationUrl (greatest elongation period); $_meeus ch. 36',
    expectedAccuracy: 'Exact arithmetic on supplied mean periods; individual dates need an ephemeris.',
    status: FormulaStatus.verified,
    errorBound: 1e-9,
    errorBoundUnit: 'day',
    validityRange: 'both sidereal periods finite and > 0 and unequal',
    method: FormulaMethod.analytic,
    kind: FormulaKind.math,
    derivation: 'Reciprocal difference of the two supplied mean periods.',
    measuredError: 1e-9,
    evaluate: (inputs) => <String, num>{
      'synodicPeriodDays': synodicPeriodDays(
        planetPeriodDays: _number(inputs, 'planetPeriodDays'),
        earthPeriodDays: inputs.containsKey('earthPeriodDays')
            ? _number(inputs, 'earthPeriodDays')
            : 365.256363,
      ),
    },
  ),
  Formula(
    id: 'egypt.civil_from_jd',
    nameAr: 'التقويم المدني المصري من اليوم اليولياني',
    nameEn: 'Egyptian civil date from Julian Day',
    field: 'egypt',
    equation:
        'year = 1 + floor((JD - epochJd)/365); '
        'month = floor(dayOfYear/30)+1; day = dayOfYear mod 30 + 1',
    inputs: const <FormulaInput>[
      FormulaInput(
        id: 'jd',
        nameAr: 'اليوم اليولياني',
        nameEn: 'Julian Day',
        unit: 'day',
        range: '>= epochJd',
      ),
    ],
    outputs: const <FormulaOutput>[
      FormulaOutput(
        id: 'civilYear',
        nameAr: 'السنة المدنية',
        nameEn: 'Civil year',
        unit: 'year',
      ),
      FormulaOutput(
        id: 'civilMonth',
        nameAr: 'الشهر المدني',
        nameEn: 'Civil month',
        unit: '1..13',
      ),
      FormulaOutput(
        id: 'civilDay',
        nameAr: 'اليوم المدني',
        nameEn: 'Civil day',
        unit: '1..30 or 1..5',
      ),
    ],
    reference: '$_egyptUrl; $_sothicUrl (epoch with confidence)',
    expectedAccuracy:
        'Exact integer-day arithmetic after an explicitly documented epoch.',
    status: FormulaStatus.verified,
    errorBound: 0,
    errorBoundUnit: 'day',
    validityRange: 'JD >= documented epoch; integer-day arithmetic',
    method: FormulaMethod.analytic,
    kind: FormulaKind.math,
    derivation: 'Floor division of the elapsed days from the documented epoch.',
    measuredError: 0,
    evaluate: (inputs) {
      final date = EgyptianCivilCalendar.censorinus().fromJd(
        _number(inputs, 'jd'),
      );
      return <String, num>{
        'civilYear': date.year,
        'civilMonth': date.month,
        'civilDay': date.day,
      };
    },
  ),
  Formula(
    id: 'egypt.jd_from_civil',
    nameAr: 'اليوم اليولياني من التقويم المدني المصري',
    nameEn: 'Julian Day from Egyptian civil date',
    field: 'egypt',
    equation: 'JD = epochJd + 365*(year-1) + 30*(month-1) + (day-1)',
    inputs: <FormulaInput>[
      const FormulaInput(
        id: 'civilYear',
        nameAr: 'السنة المدنية',
        nameEn: 'Civil year',
        unit: 'year',
        range: '>= 1',
      ),
      const FormulaInput(
        id: 'civilMonth',
        nameAr: 'الشهر المدني',
        nameEn: 'Civil month',
        unit: '1..13',
        range: '1..13',
      ),
      const FormulaInput(
        id: 'civilDay',
        nameAr: 'اليوم المدني',
        nameEn: 'Civil day',
        unit: 'day',
        range: '1..30, or 1..5 in month 13',
      ),
    ],
    outputs: const <FormulaOutput>[
      FormulaOutput(
        id: 'jd',
        nameAr: 'اليوم اليولياني',
        nameEn: 'Julian Day',
        unit: 'day',
      ),
    ],
    reference: '$_egyptUrl; $_sothicUrl (epoch with confidence)',
    expectedAccuracy:
        'Exact integer-day arithmetic after an explicitly documented epoch.',
    status: FormulaStatus.verified,
    errorBound: 0,
    errorBoundUnit: 'day',
    validityRange: 'year >= 1; month 1..13; day 1..30 or 1..5 in month 13',
    method: FormulaMethod.analytic,
    kind: FormulaKind.math,
    derivation: 'Integer-day epoch addition with explicit month lengths.',
    measuredError: 0,
    evaluate: (inputs) {
      final calendar = EgyptianCivilCalendar.censorinus();
      final date = EgyptianCivilDate(
        year: _number(inputs, 'civilYear').round(),
        month: _number(inputs, 'civilMonth').round(),
        day: _number(inputs, 'civilDay').round(),
        epoch: calendar.epoch,
      );
      return <String, num>{'jd': calendar.toJd(date)};
    },
  ),
  Formula(
    id: 'egypt.sirius_heliacal_estimate',
    nameAr: 'تقدير الطلوع الفجري لسيريوس',
    nameEn: 'Sirius heliacal-rising estimate',
    field: 'egypt',
    equation: 'h_sun <= -arcusVisionis; h_Sirius >= 2 deg; hourAngle < 0',
    inputs: <FormulaInput>[
      const FormulaInput(
        id: 'year',
        nameAr: 'السنة',
        nameEn: 'Year',
        unit: 'year',
        range: '1..2100',
      ),
      const FormulaInput(
        id: 'latitudeDeg',
        nameAr: 'خط العرض',
        nameEn: 'Latitude',
        unit: 'deg',
        range: '15..50 N',
      ),
      const FormulaInput(
        id: 'longitudeDeg',
        nameAr: 'خط الطول',
        nameEn: 'Longitude',
        unit: 'deg',
        range: '-180..180',
      ),
      const FormulaInput(
        id: 'arcusVisionisDeg',
        nameAr: 'قوس الرؤية',
        nameEn: 'Arcus visionis',
        unit: 'deg',
        range: '3..15 (default 10)',
      ),
    ],
    outputs: const <FormulaOutput>[
      FormulaOutput(
        id: 'jd',
        nameAr: 'اليوم اليولياني',
        nameEn: 'Julian Day',
        unit: 'day',
      ),
      FormulaOutput(
        id: 'sunAltitudeDeg',
        nameAr: 'ارتفاع الشمس',
        nameEn: 'Solar altitude',
        unit: 'deg',
      ),
      FormulaOutput(
        id: 'starAltitudeDeg',
        nameAr: 'ارتفاع الشعرى',
        nameEn: 'Sirius altitude',
        unit: 'deg',
      ),
    ],
    reference:
        'Gautschy (University of Basel) https://www.gautschy.ch/~rita/archast/sirius/siriuseng.htm; IMCCE $_siriusUrl',
    expectedAccuracy: 'Coordinate algorithms are Meeus-grade; the criterion is a documented model, not visibility.',
    status: FormulaStatus.experimental,
    errorBound: 2,
    errorBoundUnit: 'day',
    validityRange: 'year 1..2100; lat 15..50 N; lon -180..180; arcus 3..15 deg',
    method: FormulaMethod.numeric,
    kind: FormulaKind.empirical,
    derivation: 'Meeus coordinate search with a published, adjustable visibility criterion.',
    evaluate: (inputs) {
      final estimate = siriusHeliacalRising(
        year: _number(inputs, 'year').round(),
        latitudeDeg: _number(inputs, 'latitudeDeg'),
        longitudeEastDeg: _number(inputs, 'longitudeDeg'),
        arcusVisionisDeg: inputs.containsKey('arcusVisionisDeg')
            ? _number(inputs, 'arcusVisionisDeg')
            : 10,
      );
      if (estimate == null) {
        throw StateError('No modelled Sirius rising in the supported window');
      }
      return <String, num>{
        'jd': estimate.julianDay,
        'sunAltitudeDeg': estimate.sunAltitudeDeg,
        'starAltitudeDeg': estimate.starAltitudeDeg,
      };
    },
  ),
  Formula(
    id: 'egypt.sothic_drift',
    nameAr: 'انحراف دورة سوثيك',
    nameEn: 'Sothic-cycle drift',
    field: 'egypt',
    equation:
        'driftDays = 0.25 * ((year - epochYear) mod 1461); '
        'progress = ((year - epochYear) mod 1461)/1461',
    inputs: <FormulaInput>[
      const FormulaInput(
        id: 'year',
        nameAr: 'السنة المدنية',
        nameEn: 'Civil year',
        unit: 'year',
        range: '140..2100 for a modelled rising',
      ),
      const FormulaInput(
        id: 'latitudeDeg',
        nameAr: 'خط العرض',
        nameEn: 'Latitude',
        unit: 'deg',
        range: '15..50 N',
      ),
      const FormulaInput(
        id: 'longitudeDeg',
        nameAr: 'خط الطول',
        nameEn: 'Longitude',
        unit: 'deg',
        range: '-180..180',
      ),
    ],
    outputs: const <FormulaOutput>[
      FormulaOutput(
        id: 'driftDays',
        nameAr: 'الانحراف بالأيام',
        nameEn: 'Drift in days',
        unit: 'day',
      ),
      FormulaOutput(
        id: 'progress',
        nameAr: 'موضع الدورة',
        nameEn: 'Cycle progress',
        unit: '0..1',
      ),
      FormulaOutput(
        id: 'civilMonth',
        nameAr: 'الشهر المدني',
        nameEn: 'Civil month',
        unit: '1..13',
      ),
      FormulaOutput(
        id: 'civilDay',
        nameAr: 'اليوم المدني',
        nameEn: 'Civil day',
        unit: 'day',
      ),
    ],
    reference: '$_sothicUrl (1461 civil years; Ingham 1969 on variable length)',
    expectedAccuracy:
        'Arithmetic exact; physical cycle length is disputed and experimental.',
    status: FormulaStatus.experimental,
    errorBound: 1,
    errorBoundUnit: 'day',
    validityRange: 'year 140..2100; lat 15..50 N; lon -180..180',
    method: FormulaMethod.approximate,
    kind: FormulaKind.empirical,
    derivation: '1461 civil-year mean anchored to a modelled Sirius criterion.',
    evaluate: (inputs) {
      final drift = sothicDriftForYear(
        year: _number(inputs, 'year').round(),
        latitudeDeg: _number(inputs, 'latitudeDeg'),
        longitudeEastDeg: _number(inputs, 'longitudeDeg'),
      );
      if (drift == null) {
        throw StateError('No modelled Sothic drift in the supported window');
      }
      return <String, num>{
        'driftDays': drift.driftDays,
        'progress': drift.progress,
        'civilMonth': drift.civilDate.month,
        'civilDay': drift.civilDate.day,
      };
    },
  ),
  Formula(
    id: 'islamic.qibla_bearing',
    nameAr: 'اتجاه القبلة',
    nameEn: 'Qibla bearing',
    field: 'islamic',
    equation:
        'q = atan2(sin(DK), cos(f)tan(fK) - sin(f)cos(DK)), '
        'DK = longitude_Kaaba - longitude_observer',
    inputs: <FormulaInput>[
      const FormulaInput(
        id: 'latitudeDeg',
        nameAr: 'خط العرض',
        nameEn: 'Latitude',
        unit: 'deg',
        range: '-90..90',
      ),
      const FormulaInput(
        id: 'longitudeDeg',
        nameAr: 'خط الطول',
        nameEn: 'Longitude',
        unit: 'deg',
        range: '-180..180',
      ),
    ],
    outputs: const <FormulaOutput>[
      FormulaOutput(
        id: 'bearingDeg',
        nameAr: 'السمت من الشمال',
        nameEn: 'Bearing from north',
        unit: 'deg',
      ),
    ],
    reference:
        '$_qiblaUrl (great-circle formula; Yogyakarta ~295 deg; Cairo ~135 deg)',
    expectedAccuracy: 'About 0.001 deg on a sphere; not a religious ruling.',
    status: FormulaStatus.verified,
    errorBound: 1e-3,
    errorBoundUnit: 'deg',
    validityRange:
        'latitude -90..90 deg; longitude -180..180 deg; spherical Earth',
    method: FormulaMethod.analytic,
    kind: FormulaKind.math,
    derivation:
        'Great-circle initial bearing from atan2; not a religious ruling.',
    measuredError: 1e-6,
    evaluate: (inputs) => <String, num>{
      'bearingDeg': qiblaBearingDeg(
        _number(inputs, 'latitudeDeg'),
        _number(inputs, 'longitudeDeg'),
      ),
    },
  ),
  Formula(
    id: 'islamic.kaaba_distance',
    nameAr: 'المسافة إلى الكعبة',
    nameEn: 'Distance to the Kaaba',
    field: 'islamic',
    equation: 'h = sin²(Df/2) + cos(f)cos(fK)sin²(DK/2); d = 2R asin(sqrt(h))',
    inputs: <FormulaInput>[
      const FormulaInput(
        id: 'latitudeDeg',
        nameAr: 'خط العرض',
        nameEn: 'Latitude',
        unit: 'deg',
        range: '-90..90',
      ),
      const FormulaInput(
        id: 'longitudeDeg',
        nameAr: 'خط الطول',
        nameEn: 'Longitude',
        unit: 'deg',
        range: '-180..180',
      ),
    ],
    outputs: const <FormulaOutput>[
      FormulaOutput(
        id: 'distanceKm',
        nameAr: 'المسافة',
        nameEn: 'Distance',
        unit: 'km',
      ),
    ],
    reference: '$_qiblaUrl (great-circle method; Medina ~338 km)',
    expectedAccuracy: 'About 0.01 km with mean radius 6371.0088 km.',
    status: FormulaStatus.verified,
    errorBound: 0.01,
    errorBoundUnit: 'km',
    validityRange:
        'latitude -90..90 deg; longitude -180..180 deg; mean-radius sphere',
    method: FormulaMethod.analytic,
    kind: FormulaKind.math,
    derivation:
        'Haversine great-circle distance with the documented mean radius.',
    measuredError: 1e-6,
    evaluate: (inputs) => <String, num>{
      'distanceKm': distanceToKaabaKm(
        _number(inputs, 'latitudeDeg'),
        _number(inputs, 'longitudeDeg'),
      ),
    },
  ),
  Formula(
    id: 'astronomy.kepler_eccentric_anomaly',
    nameAr: 'معادلة كبلر الشكلية',
    nameEn: "Kepler's elliptic equation",
    field: 'astronomy',
    equation: 'M = E - e sin(E); solve E by Newton with a Brent fallback',
    inputs: <FormulaInput>[
      const FormulaInput(
        id: 'meanAnomalyRad',
        nameAr: 'المتوسط الشذوذ',
        nameEn: 'Mean anomaly',
        unit: 'rad',
        range: '-3.141592653589793..3.141592653589793',
      ),
      const FormulaInput(
        id: 'eccentricity',
        nameAr: 'الانحراف المركزي',
        nameEn: 'Eccentricity',
        unit: 'dimensionless',
        range: '0..0.99',
      ),
    ],
    outputs: const <FormulaOutput>[
      FormulaOutput(
        id: 'eccentricAnomalyRad',
        nameAr: 'الشذوذ المركزي',
        nameEn: 'Eccentric anomaly',
        unit: 'rad',
      ),
      FormulaOutput(
        id: 'residualRad',
        nameAr: 'المتبقي',
        nameEn: 'Residual',
        unit: 'rad',
      ),
    ],
    reference: '$_meeus (ch. 32, elliptic motion); Brent, ch. 4',
    expectedAccuracy: 'Below 1e-13 rad for 0 <= e <= 0.99.',
    status: FormulaStatus.verified,
    errorBound: 1e-13,
    errorBoundUnit: 'rad',
    validityRange: 'mean anomaly -pi..pi rad; eccentricity 0..0.99',
    method: FormulaMethod.numeric,
    kind: FormulaKind.math,
    derivation:
        'Pure-Dart Newton iteration seeded from M + e sin M, '
        'falling back to bracketed Brent on [-pi, pi].',
    measuredError: 1e-14,
    evaluate: (inputs) {
      final solution = keplerEccentricAnomaly(
        meanAnomalyRad: _number(inputs, 'meanAnomalyRad'),
        eccentricity: _number(inputs, 'eccentricity'),
      );
      return <String, num>{
        'eccentricAnomalyRad': solution.eccentricAnomalyRad,
        'residualRad': solution.residual,
      };
    },
  ),
  Formula(
    id: 'astronomy.kepler_series_approx',
    nameAr: 'تقريب متسلسلة كبلر من الدرجة الثالثة',
    nameEn: 'Third-order Kepler series approximation',
    field: 'astronomy',
    equation: 'E ≈ M + e sin M + (e²/2)sin2M + (e³/8)(3sin3M - sinM)',
    inputs: <FormulaInput>[
      const FormulaInput(
        id: 'meanAnomalyRad',
        nameAr: 'المتوسط الشذوذ',
        nameEn: 'Mean anomaly',
        unit: 'rad',
        range: '-3.141592653589793..3.141592653589793',
      ),
      const FormulaInput(
        id: 'eccentricity',
        nameAr: 'الانحراف المركزي',
        nameEn: 'Eccentricity',
        unit: 'dimensionless',
        range: '0..0.3',
      ),
    ],
    outputs: const <FormulaOutput>[
      FormulaOutput(
        id: 'eccentricAnomalyRad',
        nameAr: 'الشذوذ المركزي المُقرَّب',
        nameEn: 'Approximate eccentric anomaly',
        unit: 'rad',
      ),
    ],
    reference:
        '$_meeus (ch. 32, series expansion); dev/proposals/kepler_series4.json',
    expectedAccuracy:
        'Declared maximum 0.005 rad on 0 <= e <= 0.3; '
        'promoted only after dev-time holdout validation.',
    status: kApprovedProposalIds.contains('astronomy.kepler_series_approx')
        ? FormulaStatus.verified
        : FormulaStatus.experimental,
    errorBound: 0.005,
    errorBoundUnit: 'rad',
    validityRange: 'mean anomaly -pi..pi rad; eccentricity 0..0.3',
    method: FormulaMethod.approximate,
    kind: FormulaKind.math,
    derivation: kApprovedProposalIds.contains('astronomy.kepler_series_approx')
        ? 'Dev proposal measured '
              '${kApprovedProposalMeasuredErrors['astronomy.kepler_series_approx']} '
              'rad over fit and disjoint holdout grids against the pure-Dart root solver.'
        : 'Dev proposal not yet approved; retained as documentation only.',
    measuredError:
        kApprovedProposalMeasuredErrors['astronomy.kepler_series_approx'],
    evaluate: (inputs) => <String, num>{
      'eccentricAnomalyRad': keplerSeriesEstimate(
        meanAnomalyRad: _number(inputs, 'meanAnomalyRad'),
        eccentricity: _number(inputs, 'eccentricity'),
      ),
    },
  ),
];
