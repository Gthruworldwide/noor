/// Build-time bridge from the generated `maadelat/formulas.json` catalogue.
///
/// The Worker does not hand-maintain a second formula list: tool names, input
/// schemas, reference metadata and the lookup index are all derived from the
/// generated file. Each formula has a deterministic TypeScript executor below;
/// no executor reads the clock, the network or model-supplied text.
import formulaJson from '../../../../packages/maadelat/formulas.json';
import {
  Body,
  EquatorFromVector,
  GeoVector,
  Horizon,
  Observer,
  Rotation_EQJ_EQD,
  SiderealTime,
  Vector,
} from 'astronomy-engine';

export interface FormulaInputMeta {
  id: string;
  nameAr: string;
  nameEn: string;
  unit: string;
  range: string;
}

export interface FormulaOutputMeta {
  id: string;
  nameAr: string;
  nameEn: string;
  unit: string;
}

export interface FormulaRow {
  id: string;
  nameAr: string;
  nameEn: string;
  field: 'astronomy' | 'egypt' | 'islamic';
  equation: string;
  inputs: readonly FormulaInputMeta[];
  outputs: readonly FormulaOutputMeta[];
  reference: string;
  expectedAccuracy: string;
  status: 'verified' | 'experimental';
  errorBound: number;
  errorBoundUnit: string;
  measuredError: number | null;
  validityRange: string;
  method: 'analytic' | 'numeric' | 'approximate';
  kind: 'math' | 'empirical';
  derivation: string;
}

export interface CatalogReferenceMeta {
  topic: string;
  title: string;
  source: string;
  url?: string;
  errorMargin?: string;
  validityRange?: string;
  method?: FormulaRow['method'];
  kind?: FormulaRow['kind'];
}

const isRecord = (value: unknown): value is Record<string, unknown> =>
  typeof value === 'object' && value !== null && !Array.isArray(value);

const asString = (value: unknown, label: string): string => {
  if (typeof value !== 'string' || value.length === 0) {
    throw new Error(`Invalid generated formula field: ${label}`);
  }
  return value;
};

const asNumber = (value: unknown, label: string): number => {
  if (typeof value !== 'number' || !Number.isFinite(value)) {
    throw new Error(`Invalid generated formula field: ${label}`);
  }
  return value;
};

const asInputs = (value: unknown, id: string): readonly FormulaInputMeta[] => {
  if (!Array.isArray(value) || value.length === 0) {
    throw new Error(`Formula ${id} has no inputs`);
  }
  return value.map((entry, index) => {
    if (!isRecord(entry)) throw new Error(`Formula ${id} input ${index} is invalid`);
    return {
      id: asString(entry.id, `${id}.inputs[${index}].id`),
      nameAr: asString(entry.nameAr, `${id}.inputs[${index}].nameAr`),
      nameEn: asString(entry.nameEn, `${id}.inputs[${index}].nameEn`),
      unit: asString(entry.unit, `${id}.inputs[${index}].unit`),
      range: asString(entry.range, `${id}.inputs[${index}].range`),
    };
  });
};

const asOutputs = (value: unknown, id: string): readonly FormulaOutputMeta[] => {
  if (!Array.isArray(value) || value.length === 0) {
    throw new Error(`Formula ${id} has no outputs`);
  }
  return value.map((entry, index) => {
    if (!isRecord(entry)) throw new Error(`Formula ${id} output ${index} is invalid`);
    return {
      id: asString(entry.id, `${id}.outputs[${index}].id`),
      nameAr: asString(entry.nameAr, `${id}.outputs[${index}].nameAr`),
      nameEn: asString(entry.nameEn, `${id}.outputs[${index}].nameEn`),
      unit: asString(entry.unit, `${id}.outputs[${index}].unit`),
    };
  });
};

const parseRow = (value: unknown): FormulaRow => {
  if (!isRecord(value)) throw new Error('Generated formula row is not an object');
  const id = asString(value.id, 'id');
  if (!/^(astronomy|egypt|islamic)\.[a-z0-9_]+$/.test(id)) {
    throw new Error(`Invalid generated formula id: ${id}`);
  }
  const field = value.field;
  if (field !== 'astronomy' && field !== 'egypt' && field !== 'islamic') {
    throw new Error(`Invalid generated formula field: ${field}`);
  }
  const status = value.status;
  if (status !== 'verified' && status !== 'experimental') {
    throw new Error(`Invalid generated formula status: ${status}`);
  }
  const method = value.method;
  if (method !== 'analytic' && method !== 'numeric' && method !== 'approximate') {
    throw new Error(`Invalid generated formula method: ${method}`);
  }
  const kind = value.kind;
  if (kind !== 'math' && kind !== 'empirical') {
    throw new Error(`Invalid generated formula kind: ${kind}`);
  }
  const errorBound = asNumber(value.errorBound, `${id}.errorBound`);
  const measuredError =
    value.measuredError === null
      ? null
      : asNumber(value.measuredError, `${id}.measuredError`);
  if (status === 'verified' && (measuredError === null || measuredError > errorBound)) {
    throw new Error(`Verified formula ${id} lacks measured evidence within its error bound`);
  }
  return {
    id,
    nameAr: asString(value.nameAr, `${id}.nameAr`),
    nameEn: asString(value.nameEn, `${id}.nameEn`),
    field,
    equation: asString(value.equation, `${id}.equation`),
    inputs: asInputs(value.inputs, id),
    outputs: asOutputs(value.outputs, id),
    reference: asString(value.reference, `${id}.reference`),
    expectedAccuracy: asString(value.expectedAccuracy, `${id}.expectedAccuracy`),
    status,
    errorBound,
    errorBoundUnit: asString(value.errorBoundUnit, `${id}.errorBoundUnit`),
    measuredError,
    validityRange: asString(value.validityRange, `${id}.validityRange`),
    method,
    kind,
    derivation: asString(value.derivation, `${id}.derivation`),
  };
};

const allRows = (formulaJson as unknown[]).map(parseRow);

/** Every generated row, including documented experiments that are never tools. */
export const ALL_FORMULA_ROWS: readonly FormulaRow[] = Object.freeze(allRows);

/** Only dev-approved rows become model tools, lookups or reference metadata. */
export const FORMULA_ROWS: readonly FormulaRow[] = Object.freeze(
  allRows.filter((row) => row.status === 'verified'),
);

if (ALL_FORMULA_ROWS.length === 0) throw new Error('Generated formula catalogue is empty');
if (new Set(ALL_FORMULA_ROWS.map((row) => row.id)).size !== ALL_FORMULA_ROWS.length) {
  throw new Error('Generated formula catalogue has duplicate ids');
}

/** Anthropic-compatible tool name derived from a stable formula id. */
export const formulaToolName = (id: string): string => {
  const name = `formula_${id.replace(/[^A-Za-z0-9_-]/g, '_')}`;
  if (!/^[A-Za-z0-9_-]{1,64}$/.test(name)) {
    throw new Error(`Invalid formula tool name: ${name}`);
  }
  return name;
};

/** Tool names derived from the generated catalogue. */
export const FORMULA_TOOL_NAMES: readonly string[] = Object.freeze(
  FORMULA_ROWS.map((row) => formulaToolName(row.id)),
);

const firstHttpsUrl = (text: string): string | undefined =>
  text.match(/https:\/\/[^\s;)]+/)?.[0];

/** Builds reference metadata, always stating the margin for empirical rows. */
export const formulaReferenceMeta = (row: FormulaRow): CatalogReferenceMeta => {
  const url = firstHttpsUrl(row.reference);
  const margin = `±${row.errorBound} ${row.errorBoundUnit}`;
  return {
    topic: row.id,
    title: row.nameAr,
    source: row.reference,
    ...(url ? { url } : {}),
    validityRange: row.validityRange,
    method: row.method,
    kind: row.kind,
    ...(row.kind === 'empirical'
      ? {
          errorMargin:
            row.measuredError === null
              ? margin
              : `${margin} (measured ${row.measuredError} ${row.errorBoundUnit})`,
        }
      : {}),
  };
};

/** Reference metadata for the approved tool rows only. */
export const FORMULA_REFERENCE_META: Readonly<Record<string, CatalogReferenceMeta>> =
  Object.freeze(
    Object.fromEntries(
      FORMULA_ROWS.map((row) => [
        formulaToolName(row.id),
        formulaReferenceMeta(row),
      ]),
    ),
  );

const numericConstraint = (range: string): Record<string, unknown> => {
  const choices = range
    .split(',')
    .map((part) => part.trim())
    .map((part) => Number(part))
    .filter((value) => Number.isFinite(value));
  if (choices.length > 1) return { enum: choices };

  const constraint: Record<string, unknown> = {};
  const pair = range.match(/(-?\d+(?:\.\d+)?)\s*\.\.\s*(-?\d+(?:\.\d+)?)/);
  if (pair) {
    constraint.minimum = Number(pair[1]);
    constraint.maximum = Number(pair[2]);
    return constraint;
  }
  const positive = range.match(/^>\s*0(?:\s|\(|$)/);
  if (positive) constraint.exclusiveMinimum = 0;
  const lower = range.match(/^>=\s*(-?\d+(?:\.\d+)?)/);
  if (lower) constraint.minimum = Number(lower[1]);
  return constraint;
};

const formulaToolSchema = (row: FormulaRow) => {
  const properties: Record<string, unknown> = {};
  const required: string[] = [];
  for (const input of row.inputs) {
    properties[input.id] = {
      type: 'number',
      ...numericConstraint(input.range),
      description: `${input.nameEn} (${input.nameAr}); unit ${input.unit}; ${input.range}.`,
    };
    if (!input.range.includes('(default')) required.push(input.id);
  }
  return {
    type: 'object',
    additionalProperties: false,
    properties,
    required,
  };
};

/** Model tool definitions derived directly from `formulas.json`. */
export const FORMULA_TOOL_DEFINITIONS = Object.freeze(
  FORMULA_ROWS.map((row) => ({
    name: formulaToolName(row.id),
    description:
      `${row.nameEn} — ${row.equation} Expected accuracy: ${row.expectedAccuracy}. ` +
      `Valid ${row.validityRange}; error bound ±${row.errorBound} ${row.errorBoundUnit}; ` +
      `method ${row.method}; kind ${row.kind}. Status: ${row.status}.`,
    input_schema: formulaToolSchema(row),
  })),
);

const ROWS_BY_ID = new Map(FORMULA_ROWS.map((row) => [row.id, row]));
const ROWS_BY_TOOL = new Map(
  FORMULA_ROWS.map((row) => [formulaToolName(row.id), row]),
);

/** Finds a generated formula by its dotted catalogue id. */
export const findFormulaById = (id: string): FormulaRow | null =>
  ROWS_BY_ID.get(id) ?? null;

/** Finds a generated formula by its derived Worker tool name. */
export const findFormulaByTool = (name: string): FormulaRow | null =>
  ROWS_BY_TOOL.get(name) ?? null;

// ---------------------------------------------------------------------------
// Deterministic executors. These mirror the published equations in maadelat;
// they never accept a value produced by the model as an output.
// ---------------------------------------------------------------------------

const DEG = 180 / Math.PI;
const RAD = Math.PI / 180;
const MAS_TO_RAD = Math.PI / (180 * 3600 * 1000);
const EGYPT_EPOCH_JD = 1772027.5;
const SOTHIC_CYCLE_YEARS = 1461;
const KAABA_LAT_DEG = 21.422478;
const KAABA_LON_DEG = 39.825183;
const EARTH_RADIUS_KM = 6371.0088;
const SIRIUS_RA_J2000_HOURS = 6.7524760;
const SIRIUS_DEC_J2000_DEG = -16.7161161;
const SIRIUS_PM_RA_COS_DEC_MAS = -546.01;
const SIRIUS_PM_DEC_MAS = -1221.48;

const numberAt = (
  input: Record<string, unknown>,
  key: string,
  fallback?: number,
): number => {
  const value = input[key] ?? fallback;
  if (typeof value !== 'number' || !Number.isFinite(value)) {
    throw new Error(`${key} must be a finite number.`);
  }
  return value;
};

const integerAt = (
  input: Record<string, unknown>,
  key: string,
  min: number,
  max: number,
): number => {
  const value = numberAt(input, key);
  if (!Number.isInteger(value) || value < min || value > max) {
    throw new Error(`${key} must be an integer between ${min} and ${max}.`);
  }
  return value;
};

const clamp = (value: number, min: number, max: number): number =>
  Math.min(max, Math.max(min, value));

const wrapSigned = (degrees: number): number => {
  const value = ((degrees + 180) % 360 + 360) % 360 - 180;
  return Object.is(value, -0) ? 0 : value;
};

const horner = (x: number, coefficients: readonly number[]): number =>
  coefficients.reduce((total, coefficient) => total * x + coefficient, 0);

const mod2Pi = (x: number): number => {
  const result = x % (2 * Math.PI);
  return result < 0 ? result + 2 * Math.PI : result;
};

const wrapSignedPi = (x: number): number => {
  const tau = 2 * Math.PI;
  const wrapped = ((x + Math.PI) % tau + tau) % tau - Math.PI;
  return Object.is(wrapped, -0) ? 0 : wrapped;
};

/** Deterministic Kepler solver mirroring the verified pure-Dart reference. */
const solveKepler = (
  meanAnomalyRad: number,
  eccentricity: number,
): { eccentricAnomalyRad: number; residualRad: number } => {
  if (!Number.isFinite(meanAnomalyRad) || !Number.isFinite(eccentricity) ||
      eccentricity < 0 || eccentricity >= 1) {
    throw new Error('meanAnomalyRad must be finite and eccentricity in [0, 1).');
  }
  const mean = wrapSignedPi(meanAnomalyRad);
  const residual = (eccentricAnomaly: number): number =>
    mean - (eccentricAnomaly - eccentricity * Math.sin(eccentricAnomaly));
  let solution = mean + eccentricity * Math.sin(mean);
  let value = residual(solution);
  let converged = Math.abs(value) <= 1e-14;

  for (let i = 1; i <= 60 && !converged; i += 1) {
    const derivative = 1 - eccentricity * Math.cos(solution);
    if (derivative === 0) break;
    solution += value / derivative;
    value = residual(solution);
    converged = Math.abs(value) <= 1e-14;
  }

  if (!converged) {
    let lower = -Math.PI;
    let upper = Math.PI;
    let lowerValue = residual(lower);
    for (let i = 0; i < 200; i += 1) {
      const midpoint = (lower + upper) / 2;
      const midpointValue = residual(midpoint);
      if (lowerValue * midpointValue <= 0) upper = midpoint;
      else {
        lower = midpoint;
        lowerValue = midpointValue;
      }
      solution = (lower + upper) / 2;
      value = residual(solution);
      if (Math.abs(value) <= 1e-14) break;
    }
  }

  return {
    eccentricAnomalyRad: solution,
    residualRad: Math.abs(residual(solution)),
  };
};

const keplerSeriesEstimate = (meanAnomalyRad: number, eccentricity: number): number => {
  if (!Number.isFinite(meanAnomalyRad)) {
    throw new Error('meanAnomalyRad must be finite.');
  }
  if (eccentricity < 0 || eccentricity > 0.3) {
    throw new Error('eccentricity must be between 0 and 0.3 for the series.');
  }
  const mean = wrapSignedPi(meanAnomalyRad);
  const e2 = eccentricity * eccentricity;
  const e3 = e2 * eccentricity;
  return mean +
    eccentricity * Math.sin(mean) +
    0.5 * e2 * Math.sin(2 * mean) +
    0.375 * e3 * Math.sin(3 * mean) -
    0.125 * e3 * Math.sin(mean);
};

/** Meeus ch. 21 precession from J2000, including linear proper motion. */
const precessSirius = (ra: number, dec: number, epochTo: number) => {
  const s = RAD / 3600;
  const zetaCoeff = [2306.2181 * s, 0.30188 * s, 0.017998 * s];
  const zCoeff = [2306.2181 * s, 1.09468 * s, 0.018203 * s];
  const thetaCoeff = [2004.3109 * s, -0.42665 * s, -0.041833 * s];
  const t = (epochTo - 2000) * 0.01;
  const zeta = horner(t, zetaCoeff) * t;
  const z = horner(t, zCoeff) * t;
  const theta = horner(t, thetaCoeff) * t;
  const sTheta = Math.sin(theta);
  const cTheta = Math.cos(theta);
  const years = epochTo - 2000;
  const movedRa = ra + (SIRIUS_PM_RA_COS_DEC_MAS / Math.cos(dec)) * MAS_TO_RAD * years;
  const movedDec = dec + SIRIUS_PM_DEC_MAS * MAS_TO_RAD * years;
  const sDec = Math.sin(movedDec);
  const cDec = Math.cos(movedDec);
  const sRaZeta = Math.sin(movedRa + zeta);
  const cRaZeta = Math.cos(movedRa + zeta);
  const a = cDec * sRaZeta;
  const b = cTheta * cDec * cRaZeta - sTheta * sDec;
  const c = sTheta * cDec * cRaZeta + cTheta * sDec;
  const newRa = mod2Pi(Math.atan2(a, b) + z);
  const newDec = Math.abs(c) < 0.9999999999999998
    ? Math.asin(c)
    : Math.sign(c) * Math.acos(Math.sqrt(a * a + b * b));
  return { raDeg: newRa * DEG, decDeg: newDec * DEG };
};

const rotateVector = (matrix: number[][], vector: Vector): Vector =>
  new Vector(
    matrix[0][0] * vector.x + matrix[0][1] * vector.y + matrix[0][2] * vector.z,
    matrix[1][0] * vector.x + matrix[1][1] * vector.y + matrix[1][2] * vector.z,
    matrix[2][0] * vector.x + matrix[2][1] * vector.y + matrix[2][2] * vector.z,
    vector.t,
  );

const daysInMonth = (year: number, month: number): number => {
  const common = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
  const leap = [31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
  const isLeap = year % 4 === 0 && (year % 100 !== 0 || year % 400 === 0);
  return (isLeap ? leap : common)[month - 1];
};

/** Creates a true UTC Date even for ancient years 1..99. */
const utcDate = (
  year: number,
  month: number,
  day: number,
  hour = 0,
  minute = 0,
): Date => {
  const date = new Date(0);
  date.setUTCFullYear(year, month - 1, day);
  date.setUTCHours(hour, minute, 0, 0);
  return date;
};

const jdFromDate = (date: Date): number =>
  date.getTime() / 86_400_000 + 2440587.5;

interface SiriusEstimate {
  dateUtc: string;
  jd: number;
  sunAltitudeDeg: number;
  starAltitudeDeg: number;
}

/** Deterministic first-visibility estimate with an explicit arcus visionis. */
export const siriusHeliacalEstimate = (
  year: number,
  latitudeDeg: number,
  longitudeDeg: number,
  arcusVisionisDeg: number,
): SiriusEstimate => {
  if (year < 1 || year > 2100) throw new Error('year must be between 1 and 2100.');
  if (latitudeDeg < 15 || latitudeDeg > 50) {
    throw new Error('latitudeDeg must be between 15 and 50 for this criterion.');
  }
  if (longitudeDeg < -180 || longitudeDeg > 180) {
    throw new Error('longitudeDeg must be between -180 and 180.');
  }
  if (arcusVisionisDeg < 3 || arcusVisionisDeg > 15) {
    throw new Error('arcusVisionisDeg must be between 3 and 15.');
  }
  const observer = new Observer(latitudeDeg, longitudeDeg, 0);
  const starRa0 = SIRIUS_RA_J2000_HOURS * 15 * RAD;
  const starDec0 = SIRIUS_DEC_J2000_DEG * RAD;

  for (let month = 6; month <= 10; month += 1) {
    for (let day = 1; day <= daysInMonth(year, month); day += 1) {
      for (let minute = 0; minute < 1440; minute += 10) {
        const date = utcDate(year, month, day, Math.floor(minute / 60), minute % 60);
        const jd = jdFromDate(date);
        const epoch = 2000 + (jd - 2451545.0) / 365.25;
        const star = precessSirius(starRa0, starDec0, epoch);
        const sunEqj = GeoVector(Body.Sun, date, true);
        const sunEqd = rotateVector(Rotation_EQJ_EQD(date).rot, sunEqj);
        const sunEq = EquatorFromVector(sunEqd);
        const sunAltitudeDeg = Horizon(
          date,
          observer,
          sunEq.ra,
          sunEq.dec,
        ).altitude;
        const starAltitudeDeg = Horizon(
          date,
          observer,
          star.raDeg / 15,
          star.decDeg,
        ).altitude;
        const hourAngle = wrapSigned(
          SiderealTime(date) * 15 + longitudeDeg - star.raDeg,
        );
        if (
          sunAltitudeDeg <= -arcusVisionisDeg &&
          starAltitudeDeg >= 2 &&
          hourAngle < 0 &&
          hourAngle > -150
        ) {
          return {
            dateUtc: utcDate(year, month, day).toISOString(),
            jd,
            sunAltitudeDeg,
            starAltitudeDeg,
          };
        }
      }
    }
  }
  throw new Error('No modelled Sirius rising in the supported window.');
};

const civilFromJd = (jd: number) => {
  if (!Number.isFinite(jd) || jd < EGYPT_EPOCH_JD) {
    throw new Error(`jd must be finite and at least ${EGYPT_EPOCH_JD}.`);
  }
  const offset = jd - EGYPT_EPOCH_JD;
  const dayOfYear = Math.floor(offset) % 365;
  return {
    civilYear: 1 + Math.floor(offset / 365),
    civilMonth: Math.floor(dayOfYear / 30) + 1,
    civilDay: (dayOfYear % 30) + 1,
  };
};

/** Executes one generated formula tool and returns a plain numeric payload. */
export const executeFormulaTool = (
  tool: string,
  input: Record<string, unknown>,
): Record<string, unknown> => {
  const row = findFormulaByTool(tool);
  if (row === null) throw new Error(`Unknown formula tool: ${tool}`);
  switch (row.id) {
    case 'astronomy.angular_separation': {
      const ra1 = numberAt(input, 'ra1Deg');
      const ra2 = numberAt(input, 'ra2Deg');
      const dec1 = numberAt(input, 'dec1Deg');
      const dec2 = numberAt(input, 'dec2Deg');
      const cosine =
        Math.sin(dec1 * RAD) * Math.sin(dec2 * RAD) +
        Math.cos(dec1 * RAD) * Math.cos(dec2 * RAD) * Math.cos((ra1 - ra2) * RAD);
      return { separationDeg: Math.acos(clamp(cosine, -1, 1)) * DEG };
    }
    case 'astronomy.kepler_eccentric_anomaly': {
      const solution = solveKepler(
        numberAt(input, 'meanAnomalyRad'),
        numberAt(input, 'eccentricity'),
      );
      return solution;
    }
    case 'astronomy.kepler_series_approx':
      return {
        eccentricAnomalyRad: keplerSeriesEstimate(
          numberAt(input, 'meanAnomalyRad'),
          numberAt(input, 'eccentricity'),
        ),
      };
    case 'astronomy.longitude_aspect': {
      const target = numberAt(input, 'targetDeg');
      if (![0, 90, 180, 270].includes(target)) {
        throw new Error('targetDeg must be one of 0, 90, 180, 270.');
      }
      const residual = wrapSigned(
        numberAt(input, 'lambda1Deg') - numberAt(input, 'lambda2Deg') - target,
      );
      const orb = target === 90 || target === 270 ? 3 : target === 0 ? 5 : 5;
      return { residualDeg: residual, orbDeg: orb, withinOrb: Math.abs(residual) <= orb ? 1 : 0 };
    }
    case 'astronomy.parabolic_peak': {
      const left = numberAt(input, 'left');
      const middle = numberAt(input, 'middle');
      const right = numberAt(input, 'right');
      const denominator = left - 2 * middle + right;
      if (denominator === 0 || denominator > -1e-12) {
        return { offset: 0, value: middle };
      }
      const offset = 0.5 * (left - right) / denominator;
      return { offset, value: middle - 0.25 * (left - right) * offset };
    }
    case 'astronomy.greatest_elongation': {
      const inner = numberAt(input, 'inferiorOrbitAu');
      const earth = numberAt(input, 'earthOrbitAu', 1);
      if (inner <= 0 || earth <= 0 || inner >= earth) {
        throw new Error('inferiorOrbitAu must be positive and smaller than earthOrbitAu.');
      }
      return {
        elongationDeg: Math.asin(inner / earth) * DEG,
        orbDeg: 1,
      };
    }
    case 'astronomy.synodic_period': {
      const planet = numberAt(input, 'planetPeriodDays');
      const earth = numberAt(input, 'earthPeriodDays', 365.256363);
      if (planet <= 0 || earth <= 0) throw new Error('Periods must be positive.');
      const inverse = Math.abs(1 / planet - 1 / earth);
      if (inverse === 0) throw new Error('Equal periods have no synodic cycle.');
      return { synodicPeriodDays: 1 / inverse };
    }
    case 'egypt.civil_from_jd':
      return civilFromJd(numberAt(input, 'jd'));
    case 'egypt.jd_from_civil': {
      const year = integerAt(input, 'civilYear', 1, 1_000_000);
      const month = integerAt(input, 'civilMonth', 1, 13);
      const day = integerAt(input, 'civilDay', 1, month === 13 ? 5 : 30);
      return {
        jd: EGYPT_EPOCH_JD + 365 * (year - 1) + 30 * (month - 1) + (day - 1),
      };
    }
    case 'egypt.sirius_heliacal_estimate': {
      const estimate = siriusHeliacalEstimate(
        integerAt(input, 'year', 1, 2100),
        numberAt(input, 'latitudeDeg'),
        numberAt(input, 'longitudeDeg'),
        numberAt(input, 'arcusVisionisDeg', 10),
      );
      return {
        dateUtc: estimate.dateUtc,
        jd: estimate.jd,
        sunAltitudeDeg: estimate.sunAltitudeDeg,
        starAltitudeDeg: estimate.starAltitudeDeg,
      };
    }
    case 'egypt.sothic_drift': {
      const year = integerAt(input, 'year', 1, 2100);
      const latitude = numberAt(input, 'latitudeDeg');
      const longitude = numberAt(input, 'longitudeDeg');
      const estimate = siriusHeliacalEstimate(year, latitude, longitude, 10);
      const jd = jdFromDate(new Date(estimate.dateUtc));
      const civil = civilFromJd(jd);
      const offset = ((year - 1) % SOTHIC_CYCLE_YEARS + SOTHIC_CYCLE_YEARS) % SOTHIC_CYCLE_YEARS;
      return {
        driftDays: offset * 0.25,
        progress: offset / SOTHIC_CYCLE_YEARS,
        civilMonth: civil.civilMonth,
        civilDay: civil.civilDay,
      };
    }
    case 'islamic.qibla_bearing': {
      const latitude = numberAt(input, 'latitudeDeg');
      const longitude = numberAt(input, 'longitudeDeg');
      if (latitude < -90 || latitude > 90 || longitude < -180 || longitude > 180) {
        throw new Error('Coordinates are outside their documented range.');
      }
      const phi = latitude * RAD;
      const deltaLambda = (KAABA_LON_DEG - longitude) * RAD;
      const numerator = Math.sin(deltaLambda);
      const denominator =
        Math.cos(phi) * Math.tan(KAABA_LAT_DEG * RAD) - Math.sin(phi) * Math.cos(deltaLambda);
      return { bearingDeg: (Math.atan2(numerator, denominator) * DEG + 360) % 360 };
    }
    case 'islamic.kaaba_distance': {
      const latitude = numberAt(input, 'latitudeDeg');
      const longitude = numberAt(input, 'longitudeDeg');
      if (latitude < -90 || latitude > 90 || longitude < -180 || longitude > 180) {
        throw new Error('Coordinates are outside their documented range.');
      }
      const phi = latitude * RAD;
      const phiKaaba = KAABA_LAT_DEG * RAD;
      const deltaPhi = phiKaaba - phi;
      const deltaLambda = (KAABA_LON_DEG - longitude) * RAD;
      const h =
        Math.sin(deltaPhi / 2) ** 2 +
        Math.cos(phi) * Math.cos(phiKaaba) * Math.sin(deltaLambda / 2) ** 2;
      return {
        distanceKm: 2 * EARTH_RADIUS_KM * Math.asin(Math.sqrt(clamp(h, 0, 1))),
      };
    }
    default:
      throw new Error(`No deterministic executor for formula: ${row.id}`);
  }
};
