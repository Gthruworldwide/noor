/**
 * Dev-only fixture generator for the Dart astronomy facade.
 *
 * Run from server/cloudflare-worker: `npm run generate:fixtures`.
 * The output is a one-time, checked-in snapshot; Flutter tests read it from
 * `test/fixtures/` and never call the network. Generation time is metadata
 * only and does not make the data non-deterministic. Tolerances live in the
 * fixture and in docs/ASTRONOMY.md; they are never widened to hide a failure.
 */
import { mkdirSync, writeFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

import {
  AngleBetween,
  Body,
  Ecliptic,
  GeoVector,
  Observer,
  SearchHourAngle,
  SearchMoonPhase,
  SearchRiseSet,
  Seasons,
} from 'astronomy-engine';

import { iso } from '../src/astro/validate';

const VERSION = 2;
const PACKAGE_VERSION = '2.1.19';
const OUTPUT = resolve(
  fileURLToPath(new URL('../../../test/fixtures/astronomy_engine_1900_2100.json', import.meta.url)),
);

const BODIES = [
  'Sun',
  'Moon',
  'Mercury',
  'Venus',
  'Mars',
  'Jupiter',
  'Saturn',
  'Uranus',
  'Neptune',
] as const;
type BodyName = (typeof BODIES)[number];

const LOCATIONS = [
  { name: 'Cairo', latitudeDeg: 30.0444, longitudeEastDeg: 31.2357 },
  { name: 'Alexandria', latitudeDeg: 31.2001, longitudeEastDeg: 29.9187 },
  { name: 'London', latitudeDeg: 51.4779, longitudeEastDeg: -0.0015 },
  { name: 'Sydney', latitudeDeg: -33.8688, longitudeEastDeg: 151.2093 },
] as const;

const PAIRS: ReadonlyArray<readonly [BodyName, BodyName]> = [
  ['Sun', 'Moon'],
  ['Sun', 'Mercury'],
  ['Sun', 'Venus'],
  ['Sun', 'Mars'],
  ['Moon', 'Mars'],
  ['Venus', 'Jupiter'],
];

const SAMPLE_YEARS = [1900, 1950, 2000, 2050, 2100] as const;
const SAMPLE_MONTHS = [1, 7] as const;

/** Apparent geocentric ecliptic longitude/latitude of date, as in the Worker tool. */
const eclipticOfDate = (body: BodyName, date: Date) => {
  // Ecliptic() accepts an EQJ vector and already rotates to the true ecliptic
  // of date; rotating first would double-apply precession and obliquity.
  return Ecliptic(GeoVector(body as Body, date, true));
};

const utcAt = (year: number, month: number, day: number) =>
  new Date(Date.UTC(year, month - 1, day, 0, 0, 0));

const positions: Array<{
  body: BodyName;
  utc: string;
  eclipticLongitudeDeg: number;
  eclipticLatitudeDeg: number;
}> = [];
for (let year = 1900; year <= 2100; year += 10) {
  for (const month of [1, 4, 7, 10]) {
    const date = utcAt(year, month, 10);
    for (const body of BODIES) {
      const ecliptic = eclipticOfDate(body, date);
      positions.push({
        body,
        utc: iso(date),
        eclipticLongitudeDeg: ecliptic.elon,
        eclipticLatitudeDeg: ecliptic.elat,
      });
    }
  }
}

/** Frame-invariant 3D angles; the facade compares them via apparent RA/Dec. */
const separations: Array<{
  first: BodyName;
  second: BodyName;
  utc: string;
  separationDeg: number;
}> = [];
for (const year of SAMPLE_YEARS) {
  for (const month of SAMPLE_MONTHS) {
    const date = utcAt(year, month, 10);
    for (const [first, second] of PAIRS) {
      separations.push({
        first,
        second,
        utc: iso(date),
        separationDeg: AngleBetween(
          GeoVector(first as Body, date, true),
          GeoVector(second as Body, date, true),
        ),
      });
    }
  }
}

const events: Array<{
  year: number;
  kind: 'season' | 'moonPhase';
  name: string;
  utc: string;
}> = [];
for (const year of SAMPLE_YEARS) {
  const seasons = Seasons(year);
  const seasonNames = {
    marchEquinox: seasons.mar_equinox,
    juneSolstice: seasons.jun_solstice,
    septemberEquinox: seasons.sep_equinox,
    decemberSolstice: seasons.dec_solstice,
  } as const;
  for (const [name, value] of Object.entries(seasonNames)) {
    events.push({ year, kind: 'season', name, utc: iso(value.date) });
  }
  const phaseNames = {
    newMoon: 0,
    firstQuarter: 90,
    fullMoon: 180,
    lastQuarter: 270,
  } as const;
  for (const [name, target] of Object.entries(phaseNames)) {
    const found = SearchMoonPhase(target, utcAt(year, 1, 1), 40);
    if (found === null) throw new Error(`No ${name} found for ${year}`);
    events.push({ year, kind: 'moonPhase', name, utc: iso(found.date) });
  }
}

const riseSets: Array<{
  body: 'Sun' | 'Moon';
  location: string;
  utc: string;
  latitudeDeg: number;
  longitudeEastDeg: number;
  riseUtc: string | null;
  transitUtc: string | null;
  setUtc: string | null;
}> = [];
for (const location of LOCATIONS) {
  const observer = new Observer(location.latitudeDeg, location.longitudeEastDeg, 0);
  for (const year of SAMPLE_YEARS) {
    for (const month of SAMPLE_MONTHS) {
      const date = utcAt(year, month, 10);
      for (const body of ['Sun', 'Moon'] as const) {
        const bodyId = body === 'Sun' ? Body.Sun : Body.Moon;
        const rise = SearchRiseSet(bodyId, observer, 1, date, 1);
        // SearchHourAngle has no limitDays argument: its fifth parameter is
        // the search direction. Filter to the requested UTC date so transit
        // uses the same day window as rise/set and as the Dart facade.
        const transitCandidate = SearchHourAngle(bodyId, observer, 0, date, 1);
        const nextDay = new Date(date.getTime() + 86400000);
        const transit =
          transitCandidate !== null &&
          transitCandidate.time.date >= date &&
          transitCandidate.time.date < nextDay
            ? transitCandidate.time.date
            : null;
        const set = SearchRiseSet(bodyId, observer, -1, date, 1);
        riseSets.push({
          body,
          location: location.name,
          utc: iso(date),
          latitudeDeg: location.latitudeDeg,
          longitudeEastDeg: location.longitudeEastDeg,
          riseUtc: rise ? iso(rise.date) : null,
          transitUtc: transit ? iso(transit) : null,
          setUtc: set ? iso(set.date) : null,
        });
      }
    }
  }
}

const fixture = {
  version: VERSION,
  source: {
    library: 'astronomy-engine',
    version: PACKAGE_VERSION,
    license: 'MIT',
    url: 'https://github.com/cosinekitty/astronomy#readme',
    registryUrl: 'https://registry.npmjs.org/astronomy-engine/latest',
    generatedAtUtc: new Date().toISOString(),
    generator: 'server/cloudflare-worker/scripts/generate-fixtures.ts',
    command: 'npm run generate:fixtures',
  },
  tolerance: {
    eclipticPositionDeg: 1 / 60,
    angularSeparationDeg: 1 / 60,
    eventSeconds: 120,
  },
  note:
    'One-time generation only. Positions use apparent geocentric vectors rotated ' +
    'to the true ecliptic of date, matching the Worker body_position tool. ' +
    'Separations use frame-invariant geocentric vectors. Moon phase and season ' +
    'instants compare UTC; rise/transit/set covers Sun and Moon at four named ' +
    'sites at 0 m inside one UTC date, with SearchHourAngle filtered to that date.',
  positions,
  separations,
  events,
  riseSets,
};

mkdirSync(dirname(OUTPUT), { recursive: true });
writeFileSync(OUTPUT, `${JSON.stringify(fixture, null, 2)}\n`);
console.log(
  `Wrote ${OUTPUT}: ${positions.length} positions, ${separations.length} ` +
    `separations, ${events.length} events, ${riseSets.length} rise/set rows`,
);
