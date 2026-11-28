/**
 * Dev-only fixture generator for the Dart astronomy engine.
 *
 * Run from server/cloudflare-worker: `npm run generate:fixtures`.
 * The output is a one-time, checked-in snapshot; Flutter tests read it from
 * `test/fixtures/` and never call the network. Generation time is metadata
 * only and does not make the data non-deterministic.
 */
import { mkdirSync, writeFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

import {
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

const VERSION = 1;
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
] as const;
type BodyName = (typeof BODIES)[number];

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

const events: Array<{
  year: number;
  kind: 'season' | 'moonPhase';
  name: string;
  utc: string;
}> = [];
for (const year of [1900, 1950, 2000, 2050, 2100]) {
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

const cairo = new Observer(30.0444, 31.2357, 0);
const riseSets: Array<{
  body: 'Sun';
  utc: string;
  latitudeDeg: number;
  longitudeEastDeg: number;
  riseUtc: string | null;
  transitUtc: string;
  setUtc: string | null;
}> = [];
for (const year of [1900, 1950, 2000, 2050, 2100]) {
  for (const month of [1, 7]) {
    const date = utcAt(year, month, 10);
    const rise = SearchRiseSet(Body.Sun, cairo, 1, date, 1);
    const transit = SearchHourAngle(Body.Sun, cairo, 0, date, 1);
    const set = SearchRiseSet(Body.Sun, cairo, -1, date, 1);
    riseSets.push({
      body: 'Sun',
      utc: iso(date),
      latitudeDeg: cairo.latitude,
      longitudeEastDeg: cairo.longitude,
      riseUtc: rise ? iso(rise.date) : null,
      transitUtc: iso(transit.time.date),
      setUtc: set ? iso(set.date) : null,
    });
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
    eventSeconds: 120,
  },
  note:
    'One-time generation only. Positions use apparent geocentric vectors rotated ' +
    'to the true ecliptic of date, matching the Worker body_position tool. ' +
    'Moon phase and season instants compare UTC; rise/set is for Cairo at 0 m.',
  positions,
  events,
  riseSets,
};

mkdirSync(dirname(OUTPUT), { recursive: true });
writeFileSync(OUTPUT, `${JSON.stringify(fixture, null, 2)}\n`);
console.log(
  `Wrote ${OUTPUT}: ${positions.length} positions, ${events.length} events, ${riseSets.length} rise/set rows`,
);
