import assert from 'node:assert/strict';
import test from 'node:test';

import {
  ALL_FORMULA_ROWS,
  FORMULA_REFERENCE_META,
  FORMULA_ROWS,
  FORMULA_TOOL_DEFINITIONS,
  FORMULA_TOOL_NAMES,
  formulaReferenceMeta,
  formulaToolName,
} from '../src/astro/formula_catalog';
import { executeTool, TOOL_DEFINITIONS } from '../src/astro/tools';
import { TOOL_NAMES } from '../src/astro/types';

const references = {
  'pair-longitude': 'تعريف فرق خط الطول الإكليلي.',
  elongation: 'تعريف الاستطالة.',
};

const samples: Record<string, Record<string, number>> = {
  'astronomy.angular_separation': {
    ra1Deg: 0, dec1Deg: 0, ra2Deg: 90, dec2Deg: 0,
  },
  'astronomy.kepler_eccentric_anomaly': {
    meanAnomalyRad: 1.2, eccentricity: 0.75,
  },
  'astronomy.kepler_series_approx': {
    meanAnomalyRad: 1.2, eccentricity: 0.25,
  },
  'astronomy.longitude_aspect': {
    lambda1Deg: 100, lambda2Deg: 10, targetDeg: 90,
  },
  'astronomy.parabolic_peak': { left: 1, middle: 3, right: 1 },
  'astronomy.synodic_period': {
    planetPeriodDays: 224.7, earthPeriodDays: 365.256363,
  },
  'egypt.civil_from_jd': { jd: 1772027.5 },
  'egypt.jd_from_civil': { civilYear: 1, civilMonth: 1, civilDay: 1 },
  'islamic.kaaba_distance': { latitudeDeg: 24.4709, longitudeDeg: 39.6111 },
  'islamic.qibla_bearing': { latitudeDeg: 30.0444, longitudeDeg: 31.2357 },
};

test('model tool lists are derived from formulas.json with no drift', () => {
  assert.equal(ALL_FORMULA_ROWS.length, 13);
  assert.equal(FORMULA_ROWS.length, 10);
  assert.equal(new Set(FORMULA_TOOL_NAMES).size, FORMULA_ROWS.length);
  assert.deepEqual(
    TOOL_DEFINITIONS.filter((tool) => tool.name.startsWith('formula_')).map((tool) => tool.name),
    [...FORMULA_TOOL_NAMES],
  );
  for (const name of FORMULA_TOOL_NAMES) {
    assert.ok(TOOL_NAMES.includes(name), `${name} must be whitelisted`);
  }
  for (const row of FORMULA_ROWS) {
    assert.equal(formulaToolName(row.id), `formula_${row.id.replaceAll('.', '_')}`);
    assert.ok(FORMULA_TOOL_DEFINITIONS.some((tool) => tool.name === formulaToolName(row.id)));
  }
});

test('experimental proposals never become tools or lookups', () => {
  const experimental = ALL_FORMULA_ROWS.filter((row) => row.status === 'experimental');
  assert.equal(experimental.length, 3);
  for (const row of experimental) {
    const tool = formulaToolName(row.id);
    assert.ok(!FORMULA_TOOL_NAMES.includes(tool), `${tool} must not be a model tool`);
    assert.ok(!TOOL_NAMES.includes(tool), `${tool} must not be whitelisted`);
    assert.ok(!FORMULA_TOOL_DEFINITIONS.some((definition) => definition.name === tool));
    const lookup = executeTool('lookup_reference', { formula: row.id }, references);
    assert.equal(lookup.ok, false, `${row.id} must not be exposed through lookup_reference`);
  }
});

test('reference metadata carries method, validity and empirical error margins', () => {
  const empirical = ALL_FORMULA_ROWS.find((row) => row.kind === 'empirical');
  assert.ok(empirical);
  const empiricalMeta = formulaReferenceMeta(empirical!);
  assert.equal(empiricalMeta.kind, 'empirical');
  assert.match(empiricalMeta.errorMargin ?? '', /^±5 deg/);
  for (const row of FORMULA_ROWS) {
    const meta = FORMULA_REFERENCE_META[formulaToolName(row.id)];
    assert.ok(meta, `Missing reference meta for ${row.id}`);
    assert.equal(meta!.validityRange, row.validityRange);
    assert.equal(meta!.method, row.method);
    assert.equal(meta!.kind, row.kind);
  }
});

test('every generated formula executes deterministically with real numbers', () => {
  for (const row of FORMULA_ROWS) {
    const tool = formulaToolName(row.id);
    const input = samples[row.id];
    assert.ok(input, `Missing test sample for ${row.id}`);
    const first = executeTool(tool, input, references);
    const second = executeTool(tool, input, references);
    assert.equal(first.ok, true, `${tool} failed: ${first.ok ? '' : first.error}`);
    assert.deepEqual(first, second, `${tool} must be deterministic`);
    if (!first.ok) continue;
    const outputIds = row.outputs.map((output) => output.id);
    assert.deepEqual(Object.keys(first.raw).filter((key) => outputIds.includes(key)).sort(), [...outputIds].sort());
    for (const key of outputIds) {
      const value = first.raw[key];
      if (typeof value === 'number') assert.ok(Number.isFinite(value), `${tool}.${key} was not finite`);
    }
    assert.ok(first.reference.source.includes(row.reference.slice(0, 12)));
  }
});

test('generated formula results match the published worked examples', () => {
  const run = (id: string, input: Record<string, number>) => {
    const outcome = executeTool(formulaToolName(id), input, references);
    assert.equal(outcome.ok, true);
    if (!outcome.ok) throw new Error(outcome.error);
    return outcome.raw;
  };

  assert.equal(run('astronomy.angular_separation', samples['astronomy.angular_separation']!).separationDeg, 90);
  assert.equal(run('astronomy.parabolic_peak', samples['astronomy.parabolic_peak']!).value, 3);
  const synodic = run('astronomy.synodic_period', samples['astronomy.synodic_period']!);
  assert.ok(Math.abs(Number(synodic.synodicPeriodDays) - 583.9) < 0.2);
  const aspect = run('astronomy.longitude_aspect', samples['astronomy.longitude_aspect']!);
  assert.equal(aspect.residualDeg, 0);
  assert.equal(aspect.withinOrb, 1);
  const kepler = run('astronomy.kepler_eccentric_anomaly', samples['astronomy.kepler_eccentric_anomaly']!);
  assert.ok(Math.abs(Number(kepler.eccentricAnomalyRad) - 1.9078098167136417) < 1e-12);
  assert.ok(Number(kepler.residualRad) < 1e-13);
  const series = run('astronomy.kepler_series_approx', samples['astronomy.kepler_series_approx']!);
  assert.ok(Math.abs(Number(series.eccentricAnomalyRad) - 1.4497047138218189) < 1e-12);
  assert.deepEqual(run('egypt.civil_from_jd', samples['egypt.civil_from_jd']!), {
    civilYear: 1, civilMonth: 1, civilDay: 1,
  });
  assert.equal(run('egypt.jd_from_civil', samples['egypt.jd_from_civil']!).jd, 1772027.5);

  const qibla = run('islamic.qibla_bearing', samples['islamic.qibla_bearing']!);
  assert.ok(Math.abs(Number(qibla.bearingDeg) - 136.14) < 0.01);
  const distance = run('islamic.kaaba_distance', samples['islamic.kaaba_distance']!);
  assert.ok(Math.abs(Number(distance.distanceKm) - 339.68) < 0.01);
});

test('lookup_reference returns the generated formula row and its reference', () => {
  const outcome = executeTool(
    'lookup_reference',
    { formula: 'islamic.qibla_bearing' },
    references,
  );
  assert.equal(outcome.ok, true);
  if (!outcome.ok) return;
  const formula = outcome.raw.formula as { id?: string; reference?: string };
  const reference = outcome.raw.reference as { topic?: string; source?: string };
  assert.equal(formula.id, 'islamic.qibla_bearing');
  assert.match(String(formula.reference), /Qibla/);
  assert.equal(reference.topic, 'islamic.qibla_bearing');
  assert.equal(reference.source, formula.reference);
  assert.match(String(reference.url ?? ''), /^https:\/\//);
});
