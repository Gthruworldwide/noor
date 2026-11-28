/// IAU constellation identification from equatorial coordinates.
///
/// The 88 IAU boundaries and their Arabic/Latin labels are embedded in the
/// publishable `noor_sky` package (originally digitised by Olaf Frohn's
/// d3-celestial data, BSD-3-Clause, fetched 2026-11-27; attribution in
/// `assets/astronomy/NOTICE.md` and in `noor_sky/THIRD_PARTY_NOTICES.md`).
/// Ray-casting point-in-polygon unwraps the RA seam; +90° is UMi and −90° is
/// Octans. Results are IAU constellation names only — never zodiac signs.
/// This library is a compatibility export; new code should use
/// `sky_engine.dart`.
library;

export 'package:noor_sky/noor_sky.dart'
    show ConstellationCatalog, IauConstellationCatalog;
