# سجل المعادلات — Maadelat

> ملف مولّد آليًا بواسطة `dart run maadelat:export`؛ لا تُحرّره يدويًا.

كل صف هنا ينفّذ دالة حتمية في `lib/`. المعادلات ذات الحالة
`experimental` نماذج موثّقة وليست حقائق رصدية.

## astronomy

### `astronomy.angular_separation`

| البند | القيمة |
|---|---|
| الاسم | البعد الزاوي بين موضعين استوائيين / Angular separation of two equatorial places |
| المعادلة | `cos(theta) = sin(d1)sin(d2) + cos(d1)cos(d2)cos(a1-a2)` |
| المدخلات | المطلع المستقيم 1/Right ascension 1 (deg, 0..360)؛ الميل 1/Declination 1 (deg, -90..90)؛ المطلع المستقيم 2/Right ascension 2 (deg, 0..360)؛ الميل 2/Declination 2 (deg, -90..90) |
| المخرجات | البعد الزاوي/Separation (deg) |
| المرجع | Meeus, Astronomical Algorithms, 2nd ed. ch. 16 (spherical trigonometry); https://github.com/cosinekitty/astronomy#readme |
| الدقة | About 1e-10 deg of double rounding; coordinates limit physics. |
| هامش الخطأ المعلن | ±1e-10 deg (المقيس 1e-12 deg) |
| المدى الصالح | ra 0..360 deg; dec -90..90 deg; finite doubles |
| الطريقة | analytic / math |
| الحالة | verified |
| الاشتقاق | Spherical cosine law; arccos clamped to [-1, 1]. |

### `astronomy.greatest_elongation`

| البند | القيمة |
|---|---|
| الاسم | أقصى استطالة لكوكب داخلي (نموذج دائري) / Inferior-planet greatest elongation (circular model) |
| المعادلة | `sin(E) = a_inner/a_earth; E = asin(a_inner/a_earth); orb = greatestElongationOrbDeg` |
| المدخلات | نصف محور الكوكب الداخلي/Inferior orbit radius (AU, 0 < a_inner < a_earth)؛ نصف محور الأرض/Earth orbit radius (AU, > 0 (default 1)) |
| المخرجات | الاستطالة العظمى/Greatest elongation (deg)؛ نطاق العرض التعليمي/Display orb (deg) |
| المرجع | https://en.wikipedia.org/wiki/Elongation_(astronomy) (tangent-line derivation); Meeus, Astronomical Algorithms, 2nd ed. ch. 36 |
| الدقة | Circular coplanar estimate; observed Mercury 18..28 deg, Venus 45..47 deg. |
| هامش الخطأ المعلن | ±5.0 deg (نموذج تجريبي؛ قياس مستقل غير متاح) |
| المدى الصالح | 0 < a_inner < a_earth; coplanar circular approximation |
| الطريقة | approximate / empirical |
| الحالة | experimental |
| الاشتقاق | Tangent-line construction on circular coplanar orbits. |

### `astronomy.kepler_eccentric_anomaly`

| البند | القيمة |
|---|---|
| الاسم | معادلة كبلر الشكلية / Kepler's elliptic equation |
| المعادلة | `M = E - e sin(E); solve E by Newton with a Brent fallback` |
| المدخلات | المتوسط الشذوذ/Mean anomaly (rad, -3.141592653589793..3.141592653589793)؛ الانحراف المركزي/Eccentricity (dimensionless, 0..0.99) |
| المخرجات | الشذوذ المركزي/Eccentric anomaly (rad)؛ المتبقي/Residual (rad) |
| المرجع | Meeus, Astronomical Algorithms, 2nd ed. (ch. 32, elliptic motion); Brent, ch. 4 |
| الدقة | Below 1e-13 rad for 0 <= e <= 0.99. |
| هامش الخطأ المعلن | ±1e-13 rad (المقيس 1e-14 rad) |
| المدى الصالح | mean anomaly -pi..pi rad; eccentricity 0..0.99 |
| الطريقة | numeric / math |
| الحالة | verified |
| الاشتقاق | Pure-Dart Newton iteration seeded from M + e sin M, falling back to bracketed Brent on [-pi, pi]. |

### `astronomy.kepler_series_approx`

| البند | القيمة |
|---|---|
| الاسم | تقريب متسلسلة كبلر من الدرجة الثالثة / Third-order Kepler series approximation |
| المعادلة | `E ≈ M + e sin M + (e²/2)sin2M + (e³/8)(3sin3M - sinM)` |
| المدخلات | المتوسط الشذوذ/Mean anomaly (rad, -3.141592653589793..3.141592653589793)؛ الانحراف المركزي/Eccentricity (dimensionless, 0..0.3) |
| المخرجات | الشذوذ المركزي المُقرَّب/Approximate eccentric anomaly (rad) |
| المرجع | Meeus, Astronomical Algorithms, 2nd ed. (ch. 32, series expansion); dev/proposals/kepler_series4.json |
| الدقة | Declared maximum 0.005 rad on 0 <= e <= 0.3; promoted only after dev-time holdout validation. |
| هامش الخطأ المعلن | ±0.005 rad (المقيس 0.0034810223362919945 rad) |
| المدى الصالح | mean anomaly -pi..pi rad; eccentricity 0..0.3 |
| الطريقة | approximate / math |
| الحالة | verified |
| الاشتقاق | Dev proposal measured 0.0034810223362919945 rad over fit and disjoint holdout grids against the pure-Dart root solver. |

### `astronomy.longitude_aspect`

| البند | القيمة |
|---|---|
| الاسم | وضع هندسي في خط الطول الإكليلي / Geocentric ecliptic-longitude aspect |
| المعادلة | `residual = wrapSigned(lambda1 - lambda2 - target); orb = 5 deg (0/180), 3 deg (90/270)` |
| المدخلات | طول الجرم 1/Longitude 1 (deg, 0..360)؛ طول الجرم 2/Longitude 2 (deg, 0..360)؛ الزاوية المستهدفة/Target angle (deg, 0, 90, 180, 270) |
| المخرجات | الفارق الموقّع/Signed residual (deg)؛ نطاق العرض التعليمي/Display orb (deg)؛ داخل النطاق (1/0)/Within orb (1/0) (boolean) |
| المرجع | Meeus, Astronomical Algorithms, 2nd ed. ch. 25, 32-33, 36; educational orbs in docs/ASTRONOMY.md |
| الدقة | Exact arithmetic; ephemeris and orbs are documented separately. |
| هامش الخطأ المعلن | ±1e-10 deg (المقيس 0.0 deg) |
| المدى الصالح | longitudes 0..360 deg; target in {0, 90, 180, 270} |
| الطريقة | analytic / math |
| الحالة | verified |
| الاشتقاق | Signed wrap of the longitude difference; fixed educational orbs. |

### `astronomy.parabolic_peak`

| البند | القيمة |
|---|---|
| الاسم | قمة تقديرية لثلاث عيّنات متساوية التباعد / Three-sample parabolic peak |
| المعادلة | `offset = 0.5*(y1-y3)/(y1-2*y2+y3); peak = y2 - 0.25*(y1-y3)*offset` |
| المدخلات | العينة اليسرى/Left sample (deg, finite)؛ العينة الوسطى/Middle sample (deg, finite)؛ العينة اليمنى/Right sample (deg, finite) |
| المخرجات | الإزاحة بوحدة العينة/Offset in sample units (samples)؛ قيمة القمة/Peak value (deg) |
| المرجع | Meeus, Astronomical Algorithms, 2nd ed. ch. 3 (interpolation), three-point parabolic fit |
| الدقة | Quadratic on a smooth local maximum; flat triples fall back to middle. |
| هامش الخطأ المعلن | ±1e-9 deg (المقيس 0.0 deg) |
| المدى الصالح | three finite, equally spaced samples with a concave triple |
| الطريقة | approximate / math |
| الحالة | verified |
| الاشتقاق | Three-point Lagrange parabola; flat triples fall back to the middle. |

### `astronomy.synodic_period`

| البند | القيمة |
|---|---|
| الاسم | الدورة الاقترانية من فترتين فلكيتين / Synodic period from two sidereal periods |
| المعادلة | `T_syn = 1/|1/T_planet - 1/T_earth|` |
| المدخلات | الفترة المدارية للكوكب/Planet sidereal period (day, > 0)؛ الفترة المدارية للأرض/Earth sidereal period (day, > 0 (default 365.256363)) |
| المخرجات | الدورة الاقترانية/Synodic period (day) |
| المرجع | https://en.wikipedia.org/wiki/Elongation_(astronomy) (greatest elongation period); Meeus, Astronomical Algorithms, 2nd ed. ch. 36 |
| الدقة | Exact arithmetic on supplied mean periods; individual dates need an ephemeris. |
| هامش الخطأ المعلن | ±1e-9 day (المقيس 1e-9 day) |
| المدى الصالح | both sidereal periods finite and > 0 and unequal |
| الطريقة | analytic / math |
| الحالة | verified |
| الاشتقاق | Reciprocal difference of the two supplied mean periods. |

## egypt

### `egypt.civil_from_jd`

| البند | القيمة |
|---|---|
| الاسم | التقويم المدني المصري من اليوم اليولياني / Egyptian civil date from Julian Day |
| المعادلة | `year = 1 + floor((JD - epochJd)/365); month = floor(dayOfYear/30)+1; day = dayOfYear mod 30 + 1` |
| المدخلات | اليوم اليولياني/Julian Day (day, >= epochJd) |
| المخرجات | السنة المدنية/Civil year (year)؛ الشهر المدني/Civil month (1..13)؛ اليوم المدني/Civil day (1..30 or 1..5) |
| المرجع | https://en.wikipedia.org/wiki/Egyptian_calendar; https://en.wikipedia.org/wiki/Sothic_cycle (epoch with confidence) |
| الدقة | Exact integer-day arithmetic after an explicitly documented epoch. |
| هامش الخطأ المعلن | ±0.0 day (المقيس 0.0 day) |
| المدى الصالح | JD >= documented epoch; integer-day arithmetic |
| الطريقة | analytic / math |
| الحالة | verified |
| الاشتقاق | Floor division of the elapsed days from the documented epoch. |

### `egypt.jd_from_civil`

| البند | القيمة |
|---|---|
| الاسم | اليوم اليولياني من التقويم المدني المصري / Julian Day from Egyptian civil date |
| المعادلة | `JD = epochJd + 365*(year-1) + 30*(month-1) + (day-1)` |
| المدخلات | السنة المدنية/Civil year (year, >= 1)؛ الشهر المدني/Civil month (1..13, 1..13)؛ اليوم المدني/Civil day (day, 1..30, or 1..5 in month 13) |
| المخرجات | اليوم اليولياني/Julian Day (day) |
| المرجع | https://en.wikipedia.org/wiki/Egyptian_calendar; https://en.wikipedia.org/wiki/Sothic_cycle (epoch with confidence) |
| الدقة | Exact integer-day arithmetic after an explicitly documented epoch. |
| هامش الخطأ المعلن | ±0.0 day (المقيس 0.0 day) |
| المدى الصالح | year >= 1; month 1..13; day 1..30 or 1..5 in month 13 |
| الطريقة | analytic / math |
| الحالة | verified |
| الاشتقاق | Integer-day epoch addition with explicit month lengths. |

### `egypt.sirius_heliacal_estimate`

| البند | القيمة |
|---|---|
| الاسم | تقدير الطلوع الفجري لسيريوس / Sirius heliacal-rising estimate |
| المعادلة | `h_sun <= -arcusVisionis; h_Sirius >= 2 deg; hourAngle < 0` |
| المدخلات | السنة/Year (year, 1..2100)؛ خط العرض/Latitude (deg, 15..50 N)؛ خط الطول/Longitude (deg, -180..180)؛ قوس الرؤية/Arcus visionis (deg, 3..15 (default 10)) |
| المخرجات | اليوم اليولياني/Julian Day (day)؛ ارتفاع الشمس/Solar altitude (deg)؛ ارتفاع الشعرى/Sirius altitude (deg) |
| المرجع | Gautschy (University of Basel) https://www.gautschy.ch/~rita/archast/sirius/siriuseng.htm; IMCCE https://promenade.imcce.fr/en/pages6/724.html |
| الدقة | Coordinate algorithms are Meeus-grade; the criterion is a documented model, not visibility. |
| هامش الخطأ المعلن | ±2.0 day (نموذج تجريبي؛ قياس مستقل غير متاح) |
| المدى الصالح | year 1..2100; lat 15..50 N; lon -180..180; arcus 3..15 deg |
| الطريقة | numeric / empirical |
| الحالة | experimental |
| الاشتقاق | Meeus coordinate search with a published, adjustable visibility criterion. |

### `egypt.sothic_drift`

| البند | القيمة |
|---|---|
| الاسم | انحراف دورة سوثيك / Sothic-cycle drift |
| المعادلة | `driftDays = 0.25 * ((year - epochYear) mod 1461); progress = ((year - epochYear) mod 1461)/1461` |
| المدخلات | السنة المدنية/Civil year (year, 140..2100 for a modelled rising)؛ خط العرض/Latitude (deg, 15..50 N)؛ خط الطول/Longitude (deg, -180..180) |
| المخرجات | الانحراف بالأيام/Drift in days (day)؛ موضع الدورة/Cycle progress (0..1)؛ الشهر المدني/Civil month (1..13)؛ اليوم المدني/Civil day (day) |
| المرجع | https://en.wikipedia.org/wiki/Sothic_cycle (1461 civil years; Ingham 1969 on variable length) |
| الدقة | Arithmetic exact; physical cycle length is disputed and experimental. |
| هامش الخطأ المعلن | ±1.0 day (نموذج تجريبي؛ قياس مستقل غير متاح) |
| المدى الصالح | year 140..2100; lat 15..50 N; lon -180..180 |
| الطريقة | approximate / empirical |
| الحالة | experimental |
| الاشتقاق | 1461 civil-year mean anchored to a modelled Sirius criterion. |

## islamic

### `islamic.kaaba_distance`

| البند | القيمة |
|---|---|
| الاسم | المسافة إلى الكعبة / Distance to the Kaaba |
| المعادلة | `h = sin²(Df/2) + cos(f)cos(fK)sin²(DK/2); d = 2R asin(sqrt(h))` |
| المدخلات | خط العرض/Latitude (deg, -90..90)؛ خط الطول/Longitude (deg, -180..180) |
| المخرجات | المسافة/Distance (km) |
| المرجع | https://en.wikipedia.org/wiki/Qibla (great-circle method; Medina ~338 km) |
| الدقة | About 0.01 km with mean radius 6371.0088 km. |
| هامش الخطأ المعلن | ±0.01 km (المقيس 0.000001 km) |
| المدى الصالح | latitude -90..90 deg; longitude -180..180 deg; mean-radius sphere |
| الطريقة | analytic / math |
| الحالة | verified |
| الاشتقاق | Haversine great-circle distance with the documented mean radius. |

### `islamic.qibla_bearing`

| البند | القيمة |
|---|---|
| الاسم | اتجاه القبلة / Qibla bearing |
| المعادلة | `q = atan2(sin(DK), cos(f)tan(fK) - sin(f)cos(DK)), DK = longitude_Kaaba - longitude_observer` |
| المدخلات | خط العرض/Latitude (deg, -90..90)؛ خط الطول/Longitude (deg, -180..180) |
| المخرجات | السمت من الشمال/Bearing from north (deg) |
| المرجع | https://en.wikipedia.org/wiki/Qibla (great-circle formula; Yogyakarta ~295 deg; Cairo ~135 deg) |
| الدقة | About 0.001 deg on a sphere; not a religious ruling. |
| هامش الخطأ المعلن | ±0.001 deg (المقيس 0.000001 deg) |
| المدى الصالح | latitude -90..90 deg; longitude -180..180 deg; spherical Earth |
| الطريقة | analytic / math |
| الحالة | verified |
| الاشتقاق | Great-circle initial bearing from atan2; not a religious ruling. |
