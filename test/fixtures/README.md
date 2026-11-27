# Verification fixtures

These files are **one-time verification snapshots**, not runtime data and not a
network dependency. They were fetched over HTTPS on 2026-11-27 and committed so
tests remain deterministic and offline.

- `horizons_sun_20270310.txt`, `horizons_moon_20270310.txt`,
  `horizons_mars_20270310.txt`: raw NASA/JPL Horizons observer-table output for
  2027-03-10 00:00 UT.
- `horizons_2027-03-10.json`: parsed values, source URL, exact request
  parameters and fetch timestamps used by `test/astronomy/engine_bodies_test.dart`.

The Horizons `R.A._____(ICRF)_____DEC` columns are in the ICRF frame and are
**not** compared directly with Meeus equinox-of-date output. Tests compare the
`ObsEcLon`/`ObsEcLat` columns, which Horizons defines as observer-centred
IAU76/80 ecliptic-of-date apparent coordinates.

Published Meeus worked-example values used by the same tests are cited inline
with chapter and example number; they come from Meeus, *Astronomical
Algorithms*, 2nd ed. (1998), and from the golden values in the pinned
`astronomia 1.1.1` test suite.
