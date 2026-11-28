import type { AiRunner } from './llm/types';
import type { KVLike } from './llm/store';

export interface Env {
  /** Primary provider secret; optional when the AI binding is configured. */
  GEMINI_API_KEY?: string;
  /** Optional last-resort provider; constructed only when this secret exists. */
  ANTHROPIC_API_KEY?: string;
  /** Cloudflare Workers AI binding. */
  AI?: AiRunner;
  /** Optional KV bindings for the 24 h answer cache and abuse counters. */
  AI_CACHE?: KVLike;
  AI_LIMITS?: KVLike;
  ALLOWED_ORIGINS?: string;
  /** Optional Cloudflare Rate Limiting binding; enforced only when configured. */
  RATE_LIMITER?: RateLimit;

  // Model pins. Change deliberately together with tests and docs.
  GEMINI_MODEL?: string;
  WORKERS_AI_MODEL?: string;
  ANTHROPIC_MODEL?: string;

  // Numeric limits are strings when supplied as Wrangler vars.
  AI_CACHE_TTL_SECONDS?: string | number;
  AI_DEVICE_LIMIT?: string | number;
  AI_GLOBAL_DAILY_LIMIT?: string | number;
}

/** Verified live Gemini model: free tier, function calling and structured output. */
export const GEMINI_MODEL = 'gemini-3.5-flash-lite';
/** Verified live Workers AI catalog model with function calling. */
export const WORKERS_AI_MODEL = '@cf/zai-org/glm-4.7-flash';
/** Verified live Anthropic model ID (optional third provider only). */
export const ANTHROPIC_MODEL = 'claude-haiku-5-5';

/** Build the stateless generateContent endpoint without putting the key in the URL. */
export const geminiGenerateUrl = (model: string): string =>
  `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent`;

/** Rendered by the app under every calculation row; never by the model. */
export const ASTRO_DISCLAIMER = 'معلومات فلكية تعليمية، وليست تنبؤًا';
