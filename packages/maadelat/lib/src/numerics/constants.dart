/// Named physical and astronomical constants with explicit provenance.
///
/// Values are stored in one file so a documentation change and a numerical
/// change cannot drift apart. Exact values carry a zero uncertainty; measured
/// values carry the published standard uncertainty where one exists.
library;

/// One documented constant used by the numerical core and catalogue.
class PhysicalConstant {
  /// Creates an immutable constant record.
  const PhysicalConstant({
    required this.id,
    required this.nameEn,
    required this.nameAr,
    required this.value,
    required this.unit,
    required this.source,
    this.uncertainty = 0,
    this.exact = false,
  });

  /// Stable machine-readable identifier.
  final String id;

  /// English label.
  final String nameEn;

  /// Arabic label.
  final String nameAr;

  /// Numerical value in [unit].
  final double value;

  /// SI or conventional unit of [value].
  final String unit;

  /// Published source, normally an HTTPS URL or a named resolution.
  final String source;

  /// Published standard uncertainty in [unit], or zero when unknown/exact.
  final double uncertainty;

  /// Whether the value is exact by definition.
  final bool exact;

  /// Plain-data representation for generated documentation.
  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'nameEn': nameEn,
    'nameAr': nameAr,
    'value': value,
    'unit': unit,
    'source': source,
    'uncertainty': uncertainty,
    'exact': exact,
  };
}

const String _iau2015 =
    'IAU 2015 Resolution B3, https://www.iau.org/static/resolutions/'
    'Resolutions_GA28_B3.pdf';
const String _bipm2019 =
    'CODATA 2018 / SI 2019 definitions, https://physics.nist.gov/cuu/Constants/';
const String _wgs84 =
    'WGS 84 ellipsoid, https://www.epsg-registry.org/ (EPSG:4979)';
const String _jplHorizons =
    'NASA/JPL Horizons constants, https://ssd.jpl.nasa.gov/horizons/manual.html';

/// Speed of light in vacuum, exact since the 1983 SI definition.
const PhysicalConstant speedOfLight = PhysicalConstant(
  id: 'speed_of_light',
  nameEn: 'Speed of light in vacuum',
  nameAr: 'سرعة الضوء في الفراغ',
  value: 299792458,
  unit: 'm/s',
  source: _bipm2019,
  exact: true,
);

/// Newtonian constant of gravitation, CODATA 2018.
const PhysicalConstant gravitationalConstant = PhysicalConstant(
  id: 'newtonian_G',
  nameEn: 'Newtonian constant of gravitation',
  nameAr: 'ثابت الجذب العام',
  value: 6.67430e-11,
  unit: 'm^3 kg^-1 s^-2',
  source: _bipm2019,
  uncertainty: 0.00015e-11,
);

/// Astronomical unit, exact since IAU 2012 Resolution B2.
const PhysicalConstant astronomicalUnit = PhysicalConstant(
  id: 'astronomical_unit',
  nameEn: 'Astronomical unit',
  nameAr: 'الوحدة الفلكية',
  value: 149597870700,
  unit: 'm',
  source: 'IAU 2012 Resolution B2, https://www.iau.org/static/resolutions/IAU2012_English.pdf',
  exact: true,
);

/// IAU 2015 nominal solar radius.
const PhysicalConstant nominalSolarRadius = PhysicalConstant(
  id: 'nominal_solar_radius',
  nameEn: 'IAU nominal solar radius',
  nameAr: 'نصف قطر الشمس الاسمي',
  value: 6.957e8,
  unit: 'm',
  source: _iau2015,
  exact: true,
);

/// IAU 2015 nominal solar effective temperature.
const PhysicalConstant nominalSolarTemperature = PhysicalConstant(
  id: 'nominal_solar_temperature',
  nameEn: 'IAU nominal solar effective temperature',
  nameAr: 'درجة الحرارة الفعّالة الاسمية للشمس',
  value: 5772,
  unit: 'K',
  source: _iau2015,
  exact: true,
);

/// Heliocentric gravitational constant used by JPL ephemerides.
const PhysicalConstant heliocentricGM = PhysicalConstant(
  id: 'GM_sun',
  nameEn: 'Heliocentric gravitational constant',
  nameAr: 'ثابت الجذب الشمسي',
  value: 1.32712440018e20,
  unit: 'm^3/s^2',
  source: _jplHorizons,
  uncertainty: 8e9,
);

/// Geocentric gravitational constant used by JPL ephemerides.
const PhysicalConstant geocentricGM = PhysicalConstant(
  id: 'GM_earth',
  nameEn: 'Geocentric gravitational constant',
  nameAr: 'ثابت الجذب الأرضي',
  value: 3.986004418e14,
  unit: 'm^3/s^2',
  source: _jplHorizons,
  uncertainty: 8e5,
);

/// WGS 84 mean radius used by the qibla great-circle helper.
const PhysicalConstant earthMeanRadius = PhysicalConstant(
  id: 'earth_mean_radius',
  nameEn: 'Earth mean radius',
  nameAr: 'متوسط نصف قطر الأرض',
  value: 6371.0088,
  unit: 'km',
  source: _wgs84,
);

/// Julian day in SI seconds, exact by convention.
const PhysicalConstant julianDaySeconds = PhysicalConstant(
  id: 'julian_day_seconds',
  nameEn: 'Julian day',
  nameAr: 'اليوم اليولياني',
  value: 86400,
  unit: 's',
  source: 'IAU convention, Meeus ch. 7',
  exact: true,
);

/// All constants in a stable order for generated documentation.
const List<PhysicalConstant> kPhysicalConstants = <PhysicalConstant>[
  speedOfLight,
  gravitationalConstant,
  astronomicalUnit,
  nominalSolarRadius,
  nominalSolarTemperature,
  heliocentricGM,
  geocentricGM,
  earthMeanRadius,
  julianDaySeconds,
];
