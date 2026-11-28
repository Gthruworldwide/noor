import {
  AngleBetween,
  Body,
  Constellation,
  Ecliptic,
  Elongation,
  EquatorFromVector,
  GeoVector,
  Horizon,
  Illumination,
  MoonPhase,
  Observer,
  PairLongitude,
  Rotation_EQJ_EQD,
  SearchGlobalSolarEclipse,
  SearchHourAngle,
  SearchLunarEclipse,
  SearchMaxElongation,
  SearchMoonPhase,
  SearchRiseSet,
  Seasons,
  Vector,
  EclipseKind,
} from 'astronomy-engine';

import {
  FORMULA_REFERENCE_META,
  FORMULA_TOOL_DEFINITIONS,
  executeFormulaTool,
  findFormulaById,
  findFormulaByTool,
  formulaToolName,
} from './formula_catalog';
import {
  ALLOWED_BODIES,
  TOOL_NAMES,
  ToolInputError,
  UnknownToolError,
  type ReferenceMeta,
  type ReferenceStore,
  type ToolName,
  type ToolOutcome,
} from './types';
import {
  iso,
  optionalLimitDays,
  requireBody,
  requireChoice,
  requireDate,
  requireNumber,
  requireObserver,
  requireRecord,
  requireYear,
  type ValidObserver,
} from './validate';

type Input = Record<string, unknown>;

const rotate = (matrix: number[][], vector: Vector): Vector => new Vector(
  matrix[0][0] * vector.x + matrix[0][1] * vector.y + matrix[0][2] * vector.z,
  matrix[1][0] * vector.x + matrix[1][1] * vector.y + matrix[1][2] * vector.z,
  matrix[2][0] * vector.x + matrix[2][1] * vector.y + matrix[2][2] * vector.z,
  vector.t,
);

const EQJ_TO_EQD = (date: Date, vector: Vector): Vector =>
  rotate(Rotation_EQJ_EQD(date).rot, vector);

const apparentVector = (body: string, date: Date): Vector =>
  GeoVector(body as Body, date, true);

const wrapSigned = (angle: number): number => {
  const value = ((angle + 180) % 360 + 360) % 360 - 180;
  return Object.is(value, -0) ? 0 : value;
};

/** Find the next geocentric ecliptic-longitude aspect by deterministic bisection. */
const searchPairAspect = (
  first: string,
  second: string,
  target: number,
  start: Date,
  limitDays: number,
): Date | null => {
  const difference = (date: Date): number =>
    wrapSigned(PairLongitude(first as Body, second as Body, date) - target);
  const stepMs = 86_400_000;
  const startMs = start.getTime();
  const endMs = startMs + limitDays * stepMs;
  let left = new Date(startMs);
  let leftValue = difference(left);
  if (Math.abs(leftValue) < 1e-9) return left;
  for (let cursor = startMs + stepMs; cursor <= endMs; cursor += stepMs) {
    const right = new Date(cursor);
    const rightValue = difference(right);
    if (Math.abs(rightValue) < 1e-9) return right;
    if (leftValue * rightValue < 0) {
      let a = left.getTime();
      let b = cursor;
      let fa = leftValue;
      for (let i = 0; i < 60; i += 1) {
        const mid = (a + b) / 2;
        const fm = difference(new Date(mid));
        if (fa * fm <= 0) b = mid;
        else { a = mid; fa = fm; }
      }
      return new Date((a + b) / 2);
    }
    left = right;
    leftValue = rightValue;
  }
  return null;
};

const ref = (topic: string, title: string, source: string, url?: string): ReferenceMeta => ({
  topic, title, source, ...(url ? { url } : {}),
});

const AE = 'Astronomy Engine';
const AE_URL = 'https://github.com/cosinekitty/astronomy#readme';
const MEEUS = 'Meeus, Astronomical Algorithms, 2nd ed.';
const USNO = 'USNO';
const USNO_URL = 'https://aa.usno.navy.mil/';

export const REFERENCE_META: Readonly<Record<string, ReferenceMeta>> = Object.freeze({
  ...FORMULA_REFERENCE_META,
  body_position: ref('body-position', 'موضع الجرم', MEEUS, AE_URL),
  angular_separation: ref('angular-separation', 'البعد الزاوي', AE, AE_URL),
  elongation: ref('elongation', 'الاستطالة', USNO, USNO_URL),
  relative_longitude: ref('pair-longitude', 'فرق الطول الإكليلي', MEEUS, AE_URL),
  search_relative_longitude: ref('pair-longitude', 'بحث التقارن/التربيع/الاستقبال', MEEUS, AE_URL),
  moon_phase: ref('moon-phase', 'طور القمر', MEEUS, USNO_URL),
  search_moon_phase: ref('moon-phase', 'زمن طور القمر', MEEUS, USNO_URL),
  seasons: ref('seasons', 'الاعتدالان والانقلابان', MEEUS, USNO_URL),
  rise_set_transit: ref('rise-set-transit', 'الشروق والغروب والعبور', MEEUS, USNO_URL),
  search_lunar_eclipse: ref('eclipses', 'كسوف القمر', 'NASA', 'https://science.nasa.gov/eclipses/'),
  search_solar_eclipse: ref('eclipses', 'كسوف الشمس', 'NASA', 'https://science.nasa.gov/eclipses/'),
  max_elongation: ref('greatest-elongation', 'أقصى استطالة', MEEUS, AE_URL),
  illumination_and_magnitude: ref('illumination-magnitude', 'الإضاءة والقدر', AE, AE_URL),
  constellation_of: ref('constellations', 'كوكبة IAU', 'IAU', 'https://www.iau.org/public/themes/constellations/'),
  lookup_reference: ref('reference', 'مرجع مُنسَّق', 'docs/astro_reference'),
});

const referenceFor = (tool: string): ReferenceMeta => {
  const meta = REFERENCE_META[tool];
  if (!meta) throw new UnknownToolError(`Missing reference metadata: ${tool}`);
  return meta;
};

const fail = (tool: string, error: unknown): ToolOutcome => ({
  ok: false,
  error: error instanceof ToolInputError ? error.message : 'Tool execution failed.',
  reference: referenceFor(tool),
});

const succeed = (tool: string, raw: Record<string, unknown>): ToolOutcome => ({
  ok: true,
  raw,
  reference: referenceFor(tool),
});

export function executeTool(
  name: string,
  input: Input,
  references: ReferenceStore,
): ToolOutcome {
  if (!TOOL_NAMES.includes(name)) {
    throw new UnknownToolError(`Unknown tool: ${name}`);
  }
  const tool = name as ToolName;
  try {
    if (findFormulaByTool(tool)) {
      return succeed(tool, executeFormulaTool(tool, input));
    }
    switch (tool) {
      case 'body_position': {
        const body = requireBody(input.body);
        const date = requireDate(input.date);
        const observer = input.observer === undefined ? null : requireObserver(input.observer);
        const j2000 = apparentVector(body, date);
        const eq = EquatorFromVector(j2000);
        const eqOfDate = EquatorFromVector(EQJ_TO_EQD(date, j2000));
        // Ecliptic() accepts an EQJ vector and already applies precession,
        // nutation and true obliquity. Rotating first would double-apply them.
        const ecl = Ecliptic(j2000);
        const raw: Record<string, unknown> = {
          body,
          utc: iso(date),
          frame: { equatorial: 'EQJ J2000', ecliptic: 'ECT true ecliptic of date' },
          raHours: eq.ra,
          decDeg: eq.dec,
          distanceAu: eq.dist,
          eclipticLongitudeDeg: ecl.elon,
          eclipticLatitudeDeg: ecl.elat,
          constellation: Constellation(eq.ra, eq.dec).symbol,
        };
        if (observer) {
          const horizontal = Horizon(
            date,
            new Observer(observer.latitude, observer.longitude, observer.height),
            eqOfDate.ra,
            eqOfDate.dec,
            'normal',
          );
          raw.horizontal = {
            altitudeDeg: horizontal.altitude,
            azimuthDeg: horizontal.azimuth,
            refraction: 'standard 10C/1010hPa',
          };
        }
        return succeed(tool, raw);
      }
      case 'angular_separation': {
        const first = requireBody(input.first);
        const second = requireBody(input.second);
        const date = requireDate(input.date);
        return succeed(tool, {
          first,
          second,
          utc: iso(date),
          separationDeg: AngleBetween(apparentVector(first, date), apparentVector(second, date)),
        });
      }
      case 'elongation': {
        const body = requireBody(input.body);
        const date = requireDate(input.date);
        const event = Elongation(body as Body, date);
        return succeed(tool, {
          body,
          utc: iso(date),
          elongationDeg: event.elongation,
          eclipticSeparationDeg: event.ecliptic_separation,
          visibility: event.visibility,
        });
      }
      case 'relative_longitude': {
        const first = requireBody(input.first);
        const second = requireBody(input.second);
        const date = requireDate(input.date);
        return succeed(tool, {
          first,
          second,
          utc: iso(date),
          signedDifferenceDeg: wrapSigned(PairLongitude(first as Body, second as Body, date)),
          pairLongitudeDeg: PairLongitude(first as Body, second as Body, date),
        });
      }
      case 'search_relative_longitude': {
        const first = requireBody(input.first);
        const second = requireBody(input.second);
        const target = requireChoice(input.target, 'target', [0, 90, 180]);
        const date = requireDate(input.date);
        const limitDays = optionalLimitDays(input.limitDays, 7300, 730);
        const found = searchPairAspect(first, second, target, date, limitDays);
        return succeed(tool, {
          first,
          second,
          targetDeg: target,
          searchFromUtc: iso(date),
          limitDays,
          foundUtc: found ? iso(found) : null,
        });
      }
      case 'moon_phase': {
        const date = requireDate(input.date);
        return succeed(tool, { utc: iso(date), phaseAngleDeg: MoonPhase(date) });
      }
      case 'search_moon_phase': {
        const target = requireChoice(input.target, 'target', [0, 90, 180, 270]);
        const date = requireDate(input.date);
        const limitDays = optionalLimitDays(input.limitDays, 40, 40);
        const found = SearchMoonPhase(target, date, limitDays);
        return succeed(tool, {
          targetDeg: target,
          searchFromUtc: iso(date),
          limitDays,
          foundUtc: found ? iso(found.date) : null,
        });
      }
      case 'seasons': {
        const year = requireYear(input.year);
        const seasons = Seasons(year);
        return succeed(tool, {
          year,
          marchEquinoxUtc: iso(seasons.mar_equinox.date),
          juneSolsticeUtc: iso(seasons.jun_solstice.date),
          septemberEquinoxUtc: iso(seasons.sep_equinox.date),
          decemberSolsticeUtc: iso(seasons.dec_solstice.date),
        });
      }
      case 'rise_set_transit': {
        const body = requireBody(input.body);
        const date = requireDate(input.date);
        const observer: ValidObserver = requireObserver(input.observer);
        const site = new Observer(observer.latitude, observer.longitude, observer.height);
        const rise = SearchRiseSet(body as Body, site, 1, date, 1);
        const set = SearchRiseSet(body as Body, site, -1, date, 1);
        const transit = SearchHourAngle(body as Body, site, 0, date, 1);
        return succeed(tool, {
          body,
          localDate: input.date,
          observer,
          riseUtc: rise ? iso(rise.date) : null,
          transitUtc: iso(transit.time.date),
          setUtc: set ? iso(set.date) : null,
          note: 'Null means the event does not occur on this date at this site.',
        });
      }
      case 'search_lunar_eclipse': {
        const date = requireDate(input.date);
        const limitDays = optionalLimitDays(input.limitDays, 7300, 730);
        const event = SearchLunarEclipse(date);
        const within = (event.peak.date.getTime() - date.getTime()) / 86_400_000 <= limitDays;
        return succeed(tool, {
          kind: event.kind as EclipseKind,
          peakUtc: within ? iso(event.peak.date) : null,
          obscuration: within ? event.obscuration : null,
          note: 'Global lunar eclipse; local visibility is not claimed.',
        });
      }
      case 'search_solar_eclipse': {
        const date = requireDate(input.date);
        const limitDays = optionalLimitDays(input.limitDays, 7300, 730);
        const event = SearchGlobalSolarEclipse(date);
        const within = (event.peak.date.getTime() - date.getTime()) / 86_400_000 <= limitDays;
        return succeed(tool, {
          kind: event.kind as EclipseKind,
          peakUtc: within ? iso(event.peak.date) : null,
          latitude: within ? event.latitude ?? null : null,
          longitude: within ? event.longitude ?? null : null,
          note: 'Global solar eclipse peak only; this is not local visibility.',
        });
      }
      case 'max_elongation': {
        const body = requireBody(input.body);
        if (body !== 'Mercury' && body !== 'Venus') {
          throw new ToolInputError('max_elongation supports Mercury and Venus only.');
        }
        const date = requireDate(input.date);
        const limitDays = optionalLimitDays(input.limitDays, 7300, 730);
        const event = SearchMaxElongation(body as Body, date);
        const within = (event.time.date.getTime() - date.getTime()) / 86_400_000 <= limitDays;
        return succeed(tool, {
          body,
          foundUtc: within ? iso(event.time.date) : null,
          elongationDeg: within ? event.elongation : null,
          visibility: within ? event.visibility : null,
        });
      }
      case 'illumination_and_magnitude': {
        const body = requireBody(input.body);
        if (body === 'Sun') throw new ToolInputError('Illumination is not defined for the Sun.');
        const date = requireDate(input.date);
        const info = Illumination(body as Body, date);
        return succeed(tool, {
          body,
          utc: iso(date),
          magnitude: info.mag,
          phaseAngleDeg: info.phase_angle,
          illuminatedFraction: info.phase_fraction,
          geocentricDistanceAu: info.geo_dist,
          heliocentricDistanceAu: info.helio_dist,
        });
      }
      case 'constellation_of': {
        const date = requireDate(input.date);
        let raHours: number;
        let decDeg: number;
        if (input.body !== undefined) {
          const body = requireBody(input.body);
          const eq = EquatorFromVector(apparentVector(body, date));
          raHours = eq.ra;
          decDeg = eq.dec;
        } else {
          raHours = requireNumber(input.raHours, 'raHours', 0, 24);
          decDeg = requireNumber(input.decDeg, 'decDeg', -90, 90);
        }
        const info = Constellation(raHours, decDeg);
        return succeed(tool, {
          framework: 'IAU 88 constellations',
          raHours,
          decDeg,
          symbol: info.symbol,
          name: info.name,
        });
      }
      case 'lookup_reference': {
        const hasFormula = typeof input.formula === 'string';
        const hasTopic = typeof input.topic === 'string';
        if (!hasFormula && !hasTopic) {
          throw new ToolInputError('Provide formula or topic.');
        }
        if (hasFormula) {
          const formulaId = (input.formula as string).trim();
          const row = findFormulaById(formulaId);
          if (!row) throw new ToolInputError(`No generated formula: ${formulaId}`);
          return succeed(tool, {
            formula: row,
            reference: FORMULA_REFERENCE_META[formulaToolName(row.id)],
          });
        }
        const topic = (input.topic as string).trim().replace(/\.md$/, '');
        if (!/^[a-z0-9-]{1,48}$/.test(topic)) throw new ToolInputError('Invalid reference topic.');
        const text = references[topic];
        if (text === undefined) throw new ToolInputError(`No curated reference for topic: ${topic}`);
        return succeed(tool, { topic, text });
      }
      default:
        throw new UnknownToolError(`Unknown tool: ${name}`);
    }
  } catch (error) {
    return fail(tool, error);
  }
}

const numberProperty = (min: number, max: number) => ({
  type: 'number', minimum: min, maximum: max,
});

const dateProperty = { type: 'string', pattern: '^\\d{4}-\\d{2}-\\d{2}(T.*)?$' };
const bodyProperty = { type: 'string', enum: [...ALLOWED_BODIES] };
const observerProperty = {
  type: 'object',
  additionalProperties: false,
  required: ['latitude', 'longitude'],
  properties: {
    latitude: numberProperty(-90, 90),
    longitude: numberProperty(-180, 180),
    height: numberProperty(-1000, 10_000),
  },
};

const objectSchema = (
  properties: Record<string, unknown>,
  required: string[],
) => ({
  type: 'object',
  additionalProperties: false,
  properties,
  required,
});

const BASE_TOOL_DEFINITIONS = [
  {
    name: 'body_position',
    description: 'Apparent geocentric position of a body at a UTC date; optional observer adds horizontal coordinates.',
    input_schema: objectSchema({ body: bodyProperty, date: dateProperty, observer: observerProperty }, ['body', 'date']),
  },
  {
    name: 'angular_separation',
    description: 'True 3D angular separation in degrees between two bodies as seen from Earth.',
    input_schema: objectSchema({ first: bodyProperty, second: bodyProperty, date: dateProperty }, ['first', 'second', 'date']),
  },
  {
    name: 'elongation',
    description: 'Elongation from the Sun, ecliptic separation and visibility label for a body.',
    input_schema: objectSchema({ body: bodyProperty, date: dateProperty }, ['body', 'date']),
  },
  {
    name: 'relative_longitude',
    description: 'Signed geocentric ecliptic-longitude difference between two bodies.',
    input_schema: objectSchema({ first: bodyProperty, second: bodyProperty, date: dateProperty }, ['first', 'second', 'date']),
  },
  {
    name: 'search_relative_longitude',
    description: 'Find the next 0°, 90° or 180° geocentric longitude aspect between two bodies.',
    input_schema: objectSchema({
      first: bodyProperty, second: bodyProperty,
      target: { type: 'number', enum: [0, 90, 180] },
      date: dateProperty,
      limitDays: numberProperty(1, 7300),
    }, ['first', 'second', 'target', 'date']),
  },
  {
    name: 'moon_phase',
    description: 'Moon phase angle in degrees at a UTC instant.',
    input_schema: objectSchema({ date: dateProperty }, ['date']),
  },
  {
    name: 'search_moon_phase',
    description: 'Find the next new, first quarter, full or last quarter Moon.',
    input_schema: objectSchema({
      target: { type: 'number', enum: [0, 90, 180, 270] },
      date: dateProperty,
      limitDays: numberProperty(1, 40),
    }, ['target', 'date']),
  },
  {
    name: 'seasons',
    description: 'Equinox and solstice instants for a calendar year.',
    input_schema: objectSchema({ year: numberProperty(1900, 2100) }, ['year']),
  },
  {
    name: 'rise_set_transit',
    description: 'Rise, meridian transit and set at an observer location; null means no event that day.',
    input_schema: objectSchema({ body: bodyProperty, date: dateProperty, observer: observerProperty }, ['body', 'date', 'observer']),
  },
  {
    name: 'search_lunar_eclipse',
    description: 'Find the next global lunar eclipse after a date.',
    input_schema: objectSchema({ date: dateProperty, limitDays: numberProperty(1, 7300) }, ['date']),
  },
  {
    name: 'search_solar_eclipse',
    description: 'Find the next global solar eclipse after a date; not local visibility.',
    input_schema: objectSchema({ date: dateProperty, limitDays: numberProperty(1, 7300) }, ['date']),
  },
  {
    name: 'max_elongation',
    description: 'Find the next greatest elongation of Mercury or Venus.',
    input_schema: objectSchema({
      body: { type: 'string', enum: ['Mercury', 'Venus'] },
      date: dateProperty,
      limitDays: numberProperty(1, 7300),
    }, ['body', 'date']),
  },
  {
    name: 'illumination_and_magnitude',
    description: 'Illuminated fraction, phase angle and apparent magnitude of the Moon or a planet.',
    input_schema: objectSchema({ body: bodyProperty, date: dateProperty }, ['body', 'date']),
  },
  {
    name: 'constellation_of',
    description: 'IAU constellation containing a body at a date, or explicit J2000 coordinates.',
    input_schema: objectSchema({
      body: bodyProperty, date: dateProperty,
      raHours: numberProperty(0, 24), decDeg: numberProperty(-90, 90),
    }, ['date']),
  },
  {
    name: 'lookup_reference',
    description: 'Read a curated term/equation reference from docs/astro_reference.',
    input_schema: objectSchema({
      topic: {
        type: 'string',
        pattern: '^(?:[a-z0-9-]{1,48}|[a-z]+\\.[a-z0-9_]+)$',
      },
      formula: { type: 'string', pattern: '^[a-z]+\\.[a-z0-9_]+$' },
    }, []),
  },
] as const;

/** Every model-facing tool: 15 base tools plus all generated formula tools. */
export const TOOL_DEFINITIONS: readonly {
  name: string;
  description: string;
  input_schema: Record<string, unknown>;
}[] = Object.freeze([...BASE_TOOL_DEFINITIONS, ...FORMULA_TOOL_DEFINITIONS]);
