import { FORMULA_TOOL_NAMES } from './formula_catalog';

export const MIN_YEAR = 1900;
export const MAX_YEAR = 2100;
export const MAX_TOOL_CALLS = 8;
export const DEFAULT_TIMEOUT_MS = 25_000;

export const ALLOWED_BODIES = [
  'Sun', 'Moon', 'Mercury', 'Venus', 'Mars', 'Jupiter', 'Saturn',
] as const;

export type BodyName = (typeof ALLOWED_BODIES)[number];

export const BASE_TOOL_NAMES = [
  'body_position',
  'angular_separation',
  'elongation',
  'relative_longitude',
  'search_relative_longitude',
  'moon_phase',
  'search_moon_phase',
  'seasons',
  'rise_set_transit',
  'search_lunar_eclipse',
  'search_solar_eclipse',
  'max_elongation',
  'illumination_and_magnitude',
  'constellation_of',
  'lookup_reference',
] as const;

/** Base tools plus every tool derived from `maadelat/formulas.json`. */
export const TOOL_NAMES: readonly string[] = Object.freeze([
  ...BASE_TOOL_NAMES,
  ...FORMULA_TOOL_NAMES,
]);

export type ToolName = (typeof BASE_TOOL_NAMES)[number] | (typeof FORMULA_TOOL_NAMES)[number];

export type ReferenceStore = Readonly<Record<string, string>>;

export interface ReferenceMeta {
  topic: string;
  title: string;
  source: string;
  url?: string;
  errorMargin?: string;
  validityRange?: string;
  method?: 'analytic' | 'numeric' | 'approximate';
  kind?: 'math' | 'empirical';
}

export interface ToolCall {
  id: string;
  name: string;
  input: Record<string, unknown>;
}

export interface ToolRow {
  callId: string;
  tool: ToolName;
  params: Record<string, unknown>;
  raw: Record<string, unknown>;
  reference: ReferenceMeta;
}

export interface ToolSuccess {
  ok: true;
  raw: Record<string, unknown>;
  reference: ReferenceMeta;
}

export interface ToolFailure {
  ok: false;
  error: string;
  reference: ReferenceMeta;
}

export type ToolOutcome = ToolSuccess | ToolFailure;

export class ToolInputError extends Error {}
export class UnknownToolError extends Error {}
export class ToolLimitError extends Error {}
