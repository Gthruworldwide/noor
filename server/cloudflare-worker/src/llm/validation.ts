import { InvalidModelOutputError } from '../errors';
import { matchesSchema, REFS_SCHEMA } from './schema';
import type { LlmGeneration } from './types';

export const CONTROL_CHARS = /[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F]/;
export const MAX_ANSWER_CHARS = 4000;
export const MAX_REFS_CHARS = 8000;
export const MAX_EXPLANATION_CHARS = 4000;

/**
 * Output-side content guard. The prompt tells the model not to produce source
 * text; this rejects a provider that ignores it instead of relaxing the rule.
 */
const SOURCE_CLAIM = /(?:قال\s+تعالى|قال\s+رسول\s+الله|قال\s+النبي|رواه\s+(?:البخاري|مسلم|أبو\s+داود|الترمذي|النسائي|ابن\s+ماجه|مالك)|عن\s+\S+\s+(?:رضي\s+الله\s+عنه|قال)|درجة\s+(?:الحديث|الإسناد)|إسناد\s+الحديث)/;

function requireText(generation: LlmGeneration, maxChars: number): string {
  if (generation.toolCalls.length > 0) {
    throw new InvalidModelOutputError('Unexpected tool call in text mode');
  }
  const text = generation.text.trim();
  if (!text || text.length > maxChars || CONTROL_CHARS.test(text)) {
    throw new InvalidModelOutputError('Invalid text output');
  }
  return text;
}

export function validateAskGeneration(generation: LlmGeneration): void {
  const text = requireText(generation, MAX_ANSWER_CHARS);
  if (SOURCE_CLAIM.test(text)) {
    throw new InvalidModelOutputError('Model output claimed a religious source');
  }
}

export function validateRefsGeneration(generation: LlmGeneration): void {
  const text = requireText(generation, MAX_REFS_CHARS);
  let decoded: unknown;
  try {
    decoded = JSON.parse(text);
  } catch {
    throw new InvalidModelOutputError('Invalid JSON output');
  }
  if (!matchesSchema(decoded, REFS_SCHEMA)) {
    throw new InvalidModelOutputError('References failed JSON schema validation');
  }
}

/** Tool-call turns may have no prose; only the final explanation is checked. */
export function validateAstronomyGeneration(generation: LlmGeneration): void {
  if (generation.toolCalls.length > 0) return;
  const text = generation.text.trim();
  if (!text || text.length > MAX_EXPLANATION_CHARS || CONTROL_CHARS.test(text)) {
    throw new InvalidModelOutputError('Invalid astronomy explanation');
  }
  if (SOURCE_CLAIM.test(text)) {
    throw new InvalidModelOutputError('Astronomy explanation claimed a religious source');
  }
}
