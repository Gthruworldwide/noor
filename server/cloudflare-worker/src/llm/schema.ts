import type { JsonSchema } from './types';

/** Gemini accepts a subset of JSON Schema, not every keyword. */
const GEMINI_SCHEMA_FIELDS = new Set([
  'type', 'format', 'title', 'description', 'nullable', 'enum', 'items',
  'maxItems', 'minItems', 'properties', 'required', 'minProperties',
  'maxProperties', 'minimum', 'maximum', 'minLength', 'maxLength', 'pattern',
  'example', 'anyOf', 'propertyOrdering', 'default',
]);

export function geminiSchema(schema: unknown): JsonSchema {
  if (!schema || typeof schema !== 'object' || Array.isArray(schema)) return {};
  const source = schema as JsonSchema;
  const result: JsonSchema = {};
  for (const field of GEMINI_SCHEMA_FIELDS) {
    if (field in source) result[field] = source[field];
  }
  // Gemini's `enum` is a string array; numeric choices stay enforced by executeTool.
  if (Array.isArray(source.enum) && source.enum.some((value) => typeof value !== 'string')) {
    delete result.enum;
  }
  if (source.properties && typeof source.properties === 'object' && !Array.isArray(source.properties)) {
    result.properties = Object.fromEntries(
      Object.entries(source.properties as Record<string, unknown>)
        .map(([name, property]) => [name, geminiSchema(property)]),
    );
  }
  if (source.items) result.items = geminiSchema(source.items);
  if (Array.isArray(source.anyOf)) result.anyOf = source.anyOf.map(geminiSchema);
  return result;
}

const isRecord = (value: unknown): value is Record<string, unknown> =>
  typeof value === 'object' && value !== null && !Array.isArray(value);

/**
 * Minimal but strict JSON-Schema check used for every provider. Unknown schema
 * keywords are ignored; declared ones are enforced. This is deliberately not
 * relaxed for weaker providers.
 */
export function matchesSchema(value: unknown, schema: JsonSchema): boolean {
  if (!isRecord(schema)) return false;
  const type = schema.type;
  if (typeof type === 'string') {
    const ok = type === 'object' ? isRecord(value)
      : type === 'array' ? Array.isArray(value)
        : type === 'string' ? typeof value === 'string'
          : type === 'integer' ? typeof value === 'number' && Number.isInteger(value)
            : type === 'number' ? typeof value === 'number' && Number.isFinite(value)
              : type === 'boolean' ? typeof value === 'boolean'
                : type === 'null' ? value === null
                  : true;
    if (!ok) return false;
  }
  if (Array.isArray(schema.enum) && !schema.enum.includes(value as never)) return false;
  if (typeof schema.minimum === 'number' && typeof value === 'number' && value < schema.minimum) return false;
  if (typeof schema.maximum === 'number' && typeof value === 'number' && value > schema.maximum) return false;
  if (typeof schema.minLength === 'number' && typeof value === 'string' && value.length < schema.minLength) return false;
  if (typeof schema.maxLength === 'number' && typeof value === 'string' && value.length > schema.maxLength) return false;
  if (typeof schema.pattern === 'string' && typeof value === 'string') {
    try {
      if (!new RegExp(schema.pattern).test(value)) return false;
    } catch {
      return false;
    }
  }
  if (isRecord(value)) {
    const required = Array.isArray(schema.required) ? schema.required : [];
    if (required.some((key) => typeof key === 'string' && !(key in value))) return false;
    if (schema.additionalProperties === false && isRecord(schema.properties)) {
      if (Object.keys(value).some((key) => !(key in (schema.properties as object)))) return false;
    }
    if (isRecord(schema.properties)) {
      for (const [key, child] of Object.entries(schema.properties)) {
        if (key in value && !matchesSchema(value[key], child as JsonSchema)) return false;
      }
    }
  }
  if (Array.isArray(value)) {
    if (typeof schema.minItems === 'number' && value.length < schema.minItems) return false;
    if (typeof schema.maxItems === 'number' && value.length > schema.maxItems) return false;
    if (isRecord(schema.items)) {
      if (value.some((item) => !matchesSchema(item, schema.items as JsonSchema))) return false;
    }
  }
  return true;
}

/** Loose envelope only: structural bounds are enforced by `sanitizeRefs` in the handler. */
export const REFS_SCHEMA: JsonSchema = Object.freeze({
  type: 'object',
  additionalProperties: false,
  properties: {
    refs: {
      type: 'array',
      maxItems: 20,
      items: {
        type: 'object',
        additionalProperties: false,
        properties: {
          type: { type: 'string', enum: ['ayah', 'hadith'] },
          value: { type: 'string', maxLength: 32 },
          book: { type: 'string', maxLength: 32 },
          number: { type: 'integer' },
        },
      },
    },
  },
  required: ['refs'],
});
