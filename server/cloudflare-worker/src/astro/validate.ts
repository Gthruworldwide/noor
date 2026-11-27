import {
  ALLOWED_BODIES,
  MAX_YEAR,
  MIN_YEAR,
  ToolInputError,
  type BodyName,
} from './types';

export function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === 'object' && value !== null && !Array.isArray(value);
}

export function requireRecord(value: unknown, label: string): Record<string, unknown> {
  if (!isRecord(value)) throw new ToolInputError(`${label} must be an object.`);
  return value;
}

export function requireBody(value: unknown, label = 'body'): BodyName {
  if (typeof value !== 'string' || !ALLOWED_BODIES.includes(value as BodyName)) {
    throw new ToolInputError(`${label} must be one of: ${ALLOWED_BODIES.join(', ')}.`);
  }
  return value as BodyName;
}

export function optionalBody(value: unknown, label: string): BodyName | null {
  return value === undefined ? null : requireBody(value, label);
}

/** ISO UTC dates only. Date-only strings are read as 00:00 UTC. */
export function requireDate(value: unknown, label = 'date'): Date {
  if (typeof value !== 'string' || !/^\d{4}-\d{2}-\d{2}(?:T.*)?$/.test(value)) {
    throw new ToolInputError(`${label} must be an ISO UTC date/time string.`);
  }
  const date = new Date(value.endsWith('Z') || value.includes('+') || /T\d\d:\d\d/.test(value)
    ? value
    : `${value}T00:00:00Z`);
  if (Number.isNaN(date.getTime())) throw new ToolInputError(`${label} is not a valid date.`);
  const year = date.getUTCFullYear();
  if (year < MIN_YEAR || year > MAX_YEAR) {
    throw new ToolInputError(`date year must be between ${MIN_YEAR} and ${MAX_YEAR}.`);
  }
  return date;
}

export function requireYear(value: unknown): number {
  if (typeof value !== 'number' || !Number.isInteger(value)) {
    throw new ToolInputError('year must be an integer.');
  }
  if (value < MIN_YEAR || value > MAX_YEAR) {
    throw new ToolInputError(`year must be between ${MIN_YEAR} and ${MAX_YEAR}.`);
  }
  return value;
}

export function requireNumber(
  value: unknown,
  label: string,
  min: number,
  max: number,
): number {
  if (typeof value !== 'number' || !Number.isFinite(value)) {
    throw new ToolInputError(`${label} must be a finite number.`);
  }
  if (value < min || value > max) {
    throw new ToolInputError(`${label} must be between ${min} and ${max}.`);
  }
  return value;
}

export function requireChoice(value: unknown, label: string, choices: readonly number[]): number {
  if (typeof value !== 'number' || !choices.includes(value)) {
    throw new ToolInputError(`${label} must be one of: ${choices.join(', ')}.`);
  }
  return value;
}

export interface ValidObserver {
  latitude: number;
  longitude: number;
  height: number;
}

export function requireObserver(value: unknown): ValidObserver {
  const raw = requireRecord(value, 'observer');
  return {
    latitude: requireNumber(raw.latitude, 'observer.latitude', -90, 90),
    longitude: requireNumber(raw.longitude, 'observer.longitude', -180, 180),
    height: raw.height === undefined
      ? 0
      : requireNumber(raw.height, 'observer.height', -1000, 10_000),
  };
}

export function optionalLimitDays(value: unknown, max: number, fallback: number): number {
  if (value === undefined) return fallback;
  const days = requireNumber(value, 'limitDays', 1, max);
  return Math.floor(days);
}

export function iso(date: Date): string {
  return date.toISOString();
}
