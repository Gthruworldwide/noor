import { runAstronomyLoop } from './astro/loop';
import {
  ToolLimitError,
  UnknownToolError,
  type ReferenceStore,
} from './astro/types';
import {
  ANTHROPIC_MODEL,
  ASTRO_DISCLAIMER,
  GEMINI_MODEL,
  WORKERS_AI_MODEL,
  type Env,
} from './env';
import { LlmUnavailableError } from './errors';
import { createLlmOrchestrator, createProviders } from './llm/orchestrator';
import { REFS_SCHEMA } from './llm/schema';
import { PROPER_NAMES } from './llm/proper_names';
import {
  ASK_SYSTEM_PROMPT,
  DISCLAIMER,
  REFS_SYSTEM_PROMPT,
  withProperNames,
} from './llm/prompts';
import {
  createCounterStore,
  createJsonCache,
  hashKey,
  type StoreDeps,
} from './llm/store';
import type { LlmProvider } from './llm/types';
import {
  validateAskGeneration,
  validateRefsGeneration,
} from './llm/validation';

const MIN_QUESTION_CHARS = 5;
const MAX_QUESTION_CHARS = 1500;
/** The JSON envelope is small; anything larger is rejected before parsing. */
const MAX_BODY_BYTES = 12_000;
const DEFAULT_UPSTREAM_TIMEOUT_MS = 20_000;
const DEFAULT_CACHE_TTL_SECONDS = 86_400;
const DEFAULT_DEVICE_LIMIT = 30;
const DEFAULT_GLOBAL_DAILY_LIMIT = 10_000;
const DEVICE_ID_PATTERN = /^[A-Za-z0-9_-]{16,64}$/;
/** Longest surah (Al-Baqarah) has 286 ayahs; this is a structural bound, not a claim. */
const MAX_AYAH_NUMBER = 286;
const MAX_HADITH_NUMBER = 100_000;
const CONTROL_CHARS = /[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F]/;

export type Mode = 'ask' | 'refs' | 'astronomy';

export interface HandlerDeps {
  fetchImpl?: typeof fetch;
  references?: ReferenceStore;
  timeoutMs?: number;
  upstreamTimeoutMs?: number;
  /** Explicit providers are used by tests and by embedders with custom bindings. */
  providers?: readonly LlmProvider[];
  store?: StoreDeps;
}

function allowedOrigin(request: Request, env: Env): string | null {
  const origin = request.headers.get('Origin');
  if (!origin) return '*'; // Native mobile clients commonly do not send Origin.
  const allowed = (env.ALLOWED_ORIGINS ?? '')
    .split(',')
    .map((value) => value.trim())
    .filter(Boolean);
  return allowed.includes(origin) ? origin : null;
}

function corsHeaders(origin: string): Record<string, string> {
  return {
    'Access-Control-Allow-Origin': origin,
    'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
    'Access-Control-Allow-Headers': 'Content-Type, X-Device-ID',
    'Access-Control-Max-Age': '86400',
    'Cache-Control': 'no-store',
    'X-Content-Type-Options': 'nosniff',
    Vary: 'Origin',
  };
}

function positiveInt(value: string | number | undefined, fallback: number): number {
  const parsed = typeof value === 'number' ? value : Number(value);
  return Number.isFinite(parsed) && parsed > 0 ? Math.floor(parsed) : fallback;
}

/**
 * Read at most `maxBytes` of the request body. `Content-Length` is advisory:
 * a client can omit it, so the stream itself is bounded and cancelled on overflow.
 */
async function readBodyWithLimit(request: Request, maxBytes: number): Promise<string | null> {
  if (!request.body) return '';
  const reader = request.body.getReader();
  const decoder = new TextDecoder();
  let bytes = 0;
  let text = '';
  try {
    for (;;) {
      const { done, value } = await reader.read();
      if (done) break;
      bytes += value.byteLength;
      if (bytes > maxBytes) {
        await reader.cancel().catch(() => undefined);
        return null;
      }
      text += decoder.decode(value, { stream: true });
    }
    text += decoder.decode();
    return text;
  } finally {
    reader.releaseLock();
  }
}

/** Collapse whitespace so padding cannot bypass the length window; reject control bytes. */
function normalizeQuestion(raw: string): string | null {
  if (CONTROL_CHARS.test(raw)) return null;
  const collapsed = raw.replace(/[ \t\r\n]+/g, ' ').trim();
  if (collapsed.length < MIN_QUESTION_CHARS || collapsed.length > MAX_QUESTION_CHARS) return null;
  return collapsed;
}

/** Never trust model output as canon: keep only well-formed, known references. */
function sanitizeRefs(value: unknown): Array<Record<string, unknown>> {
  if (!value || typeof value !== 'object') return [];
  const rawRefs = (value as { refs?: unknown }).refs;
  if (!Array.isArray(rawRefs)) return [];
  const clean: Array<Record<string, unknown>> = [];
  for (const item of rawRefs.slice(0, 20)) {
    if (!item || typeof item !== 'object') continue;
    const ref = item as Record<string, unknown>;
    if (ref.type === 'ayah' && typeof ref.value === 'string') {
      const match = /^(\d{1,3}):(\d{1,3})$/.exec(ref.value);
      if (!match) continue;
      const surah = Number(match[1]);
      const ayah = Number(match[2]);
      if (surah >= 1 && surah <= 114 && ayah >= 1 && ayah <= MAX_AYAH_NUMBER) {
        clean.push({ type: 'ayah', value: ref.value });
      }
    } else if (ref.type === 'hadith' &&
        typeof ref.book === 'string' &&
        ['bukhari', 'muslim', 'abudawud', 'tirmidhi', 'nasai', 'ibnmajah', 'malik', 'nawawi', 'qudsi'].includes(ref.book) &&
        Number.isInteger(ref.number) &&
        (ref.number as number) >= 1 &&
        (ref.number as number) <= MAX_HADITH_NUMBER) {
      clean.push({ type: 'hadith', book: ref.book, number: ref.number });
    }
  }
  return clean;
}

export function createHandler(deps: HandlerDeps = {}) {
  const fetchImpl = deps.fetchImpl ?? fetch;
  return {
    async fetch(request: Request, env: Env): Promise<Response> {
      const origin = allowedOrigin(request, env);
      if (origin === null) return new Response('Origin not allowed', { status: 403 });

      const headers = corsHeaders(origin);
      if (request.method === 'OPTIONS') return new Response(null, { status: 204, headers });

      const providers = deps.providers ?? createProviders(env, {
        fetchImpl,
        defaultTimeoutMs: deps.upstreamTimeoutMs ?? DEFAULT_UPSTREAM_TIMEOUT_MS,
      });
      const pathSegments = new URL(request.url).pathname.split('/').filter(Boolean);
      const isHealthRequest = pathSegments.at(-1) === 'health';
      if (request.method === 'GET' && isHealthRequest) {
        if (providers.length === 0) {
          return Response.json(
            { code: 'AI_NOT_CONFIGURED', status: 'not_configured' },
            { status: 503, headers },
          );
        }
        // Deliberately does not call a provider or reveal provider names/secrets.
        return Response.json({ status: 'ready' }, { status: 200, headers });
      }
      if (request.method !== 'POST') {
        return Response.json({ error: 'Method not allowed' }, { status: 405, headers });
      }

      if (providers.length === 0) {
        return Response.json(
          { code: 'AI_NOT_CONFIGURED', error: 'AI service is not configured' },
          { status: 503, headers },
        );
      }

      // Per-IP limit is enforced only when the Cloudflare binding is configured.
      // The binding is the abuse control; the size caps below are defence in depth.
      if (env.RATE_LIMITER) {
        try {
          const key = request.headers.get('CF-Connecting-IP') ?? 'unknown';
          const outcome = await env.RATE_LIMITER.limit({ key });
          if (!outcome.success) {
            return Response.json(
              { code: 'AI_RATE_LIMITED', error: 'تم تجاوز حد الطلبات. حاول بعد قليل.' },
              { status: 429, headers: { ...headers, 'Retry-After': '60' } },
            );
          }
        } catch {
          // Do not misreport a rate-limit infrastructure outage as an LLM outage.
          return Response.json(
            { code: 'AI_RATE_LIMIT_UNAVAILABLE', error: 'Rate-limit service is unavailable' },
            { status: 503, headers: { ...headers, 'Retry-After': '60' } },
          );
        }
      }

      const declaredLength = Number(request.headers.get('Content-Length') ?? '0');
      if (Number.isFinite(declaredLength) && declaredLength > MAX_BODY_BYTES) {
        return Response.json({ error: 'Request too large' }, { status: 413, headers });
      }

      let raw: string | null;
      try {
        raw = await readBodyWithLimit(request, MAX_BODY_BYTES);
      } catch {
        return Response.json({ error: 'Could not read request body' }, { status: 400, headers });
      }
      if (raw === null) return Response.json({ error: 'Request too large' }, { status: 413, headers });

      let body: unknown;
      try {
        body = JSON.parse(raw);
      } catch {
        return Response.json({ error: 'Invalid JSON' }, { status: 400, headers });
      }
      if (!body || typeof body !== 'object' || Array.isArray(body)) {
        return Response.json({ error: 'Invalid JSON' }, { status: 400, headers });
      }
      const payload = body as { question?: unknown; mode?: unknown };
      if (payload.mode !== undefined &&
          payload.mode !== 'ask' &&
          payload.mode !== 'refs' &&
          payload.mode !== 'astronomy') {
        return Response.json({ error: 'Unknown mode' }, { status: 400, headers });
      }
      const question = payload.question;
      if (typeof question !== 'string') {
        return Response.json({ error: 'Question must be between 5 and 1500 characters' }, { status: 400, headers });
      }
      const cleanQuestion = normalizeQuestion(question);
      if (cleanQuestion === null) {
        return Response.json({ error: 'Question must be between 5 and 1500 characters' }, { status: 400, headers });
      }
      const mode: Mode = payload.mode === 'refs'
        ? 'refs'
        : payload.mode === 'astronomy'
          ? 'astronomy'
          : 'ask';

      // Hashed counters only: no question, device ID or location is stored.
      const now = deps.store?.now?.() ?? new Date();
      const day = now.toISOString().slice(0, 10);
      const cache = createJsonCache({
        kv: deps.store?.kv ?? env.AI_CACHE,
        cacheApi: deps.store?.cacheApi,
        now: deps.store?.now,
      });
      const cacheTtlSeconds = positiveInt(env.AI_CACHE_TTL_SECONDS, DEFAULT_CACHE_TTL_SECONDS);
      const counters = createCounterStore({
        kv: deps.store?.kv ?? env.AI_LIMITS,
        cacheApi: deps.store?.cacheApi,
        now: deps.store?.now,
      });
      const rawDevice = request.headers.get('X-Device-ID') ?? 'unknown';
      const deviceId = DEVICE_ID_PATTERN.test(rawDevice) ? rawDevice : 'unknown';
      const deviceKey = `ai:device:v1:${await hashKey(`${deviceId}:${day}`)}`;
      const globalKey = `ai:global:v1:${await hashKey(`all:${day}`)}`;
      try {
        const deviceCount = await counters.increment(deviceKey, cacheTtlSeconds);
        const globalCount = await counters.increment(globalKey, cacheTtlSeconds);
        if (deviceCount > positiveInt(env.AI_DEVICE_LIMIT, DEFAULT_DEVICE_LIMIT) ||
            globalCount > positiveInt(env.AI_GLOBAL_DAILY_LIMIT, DEFAULT_GLOBAL_DAILY_LIMIT)) {
          return Response.json(
            { error: 'تم تجاوز حد الطلبات. حاول لاحقًا.' },
            { status: 429, headers: { ...headers, 'Retry-After': '3600' } },
          );
        }
      } catch {
        // Fail closed: an unavailable abuse counter must not silently disable limits.
        return Response.json(
          { code: 'AI_RATE_LIMIT_UNAVAILABLE', error: 'Rate-limit storage is unavailable' },
          { status: 503, headers: { ...headers, 'Retry-After': '60' } },
        );
      }

      const cacheKey = `ai:answer:v2:${await hashKey([
        mode, cleanQuestion,
        env.GEMINI_MODEL ?? GEMINI_MODEL,
        env.WORKERS_AI_MODEL ?? WORKERS_AI_MODEL,
        env.ANTHROPIC_MODEL ?? ANTHROPIC_MODEL,
      ].join('|'))}`;
      let cached: Record<string, unknown> | null = null;
      try {
        cached = await cache.get<Record<string, unknown>>(cacheKey);
      } catch {
        cached = null;
      }
      if (cached) return Response.json(cached, { status: 200, headers });

      const orchestrator = createLlmOrchestrator(providers);
      try {
        let responseBody: Record<string, unknown>;
        if (mode === 'astronomy') {
          if (!deps.references) {
            return Response.json(
              { code: 'AI_REFERENCES_NOT_CONFIGURED', error: 'Reference library is not configured' },
              { status: 503, headers },
            );
          }
          const loop = await runAstronomyLoop({
            question: cleanQuestion,
            llm: orchestrator,
            references: deps.references,
            timeoutMs: deps.timeoutMs,
          });
          responseBody = {
            mode: 'astronomy',
            results: loop.results,
            explanation: loop.explanation,
            toolCallCount: loop.toolCallCount,
            disclaimer: ASTRO_DISCLAIMER,
          };
        } else {
          const system = withProperNames(
            mode === 'refs' ? REFS_SYSTEM_PROMPT : ASK_SYSTEM_PROMPT,
            PROPER_NAMES,
          );
          const generation = await orchestrator.generate({
            messages: [
              { role: 'system', text: system },
              { role: 'user', text: cleanQuestion },
            ],
            jsonSchema: mode === 'refs' ? REFS_SCHEMA : undefined,
            maxOutputTokens: mode === 'refs' ? 400 : 1200,
            timeoutMs: deps.upstreamTimeoutMs ?? DEFAULT_UPSTREAM_TIMEOUT_MS,
            validate: mode === 'refs' ? validateRefsGeneration : validateAskGeneration,
          });
          if (mode === 'refs') {
            const decoded = JSON.parse(generation.text) as unknown;
            responseBody = { refs: sanitizeRefs(decoded) };
          } else {
            responseBody = { answer: generation.text, disclaimer: DISCLAIMER };
          }
        }

        await cache.put(cacheKey, responseBody, cacheTtlSeconds).catch(() => undefined);
        return Response.json(responseBody, { status: 200, headers });
      } catch (error) {
        if (error instanceof LlmUnavailableError) {
          return Response.json(
            { code: 'AI_UNAVAILABLE', error: 'AI service is not available' },
            { status: 503, headers },
          );
        }
        if (error instanceof ToolLimitError) {
          return Response.json({ error: 'تم تجاوز حد الأدوات أو المهلة.' }, { status: 429, headers });
        }
        if (error instanceof UnknownToolError) {
          return Response.json({ error: 'أداة غير مسموحة.' }, { status: 400, headers });
        }
        // Do not forward provider response bodies; they can contain sensitive diagnostics.
        return Response.json(
          { code: 'AI_GATEWAY_ERROR', error: 'تعذر الحصول على إجابة من مزود الخدمة.' },
          { status: 502, headers },
        );
      }
    },
  };
}
