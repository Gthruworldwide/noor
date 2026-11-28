import { runAstronomyLoop } from './astro/loop';
import {
  ToolLimitError,
  UnknownToolError,
  type ReferenceStore,
} from './astro/types';
import {
  ASTRO_DISCLAIMER,
  GEMINI_MODEL,
  geminiGenerateUrl,
  type Env,
} from './env';
import { ProviderBusyError, UpstreamTimeoutError } from './errors';

const DISCLAIMER = 'هذه معلومات عامة وليست فتوى، وللحالات الخاصة راجع دار الإفتاء المصرية أو عالمًا مؤهلًا.';

const ASK_SYSTEM_PROMPT = `أنت مساعد معلومات إسلامية عام باللغة العربية البسيطة. لا تصدر فتوى شخصية أو حكمًا جازمًا على حالة ناقصة التفاصيل.
- اشرح المبادئ العامة بلغة واضحة ومحترمة، وبيّن مواضع اختلاف المذاهب المعروفة دون ادعاء إجماع غير موثق.
- لا تخترع آية أو حديثًا أو سندًا أو تخريجًا أو درجة حديث أو اسم كتاب أو رقم مرجع.
- لا تقتبس نصًا دينيًا من ذاكرتك. إذا سُئلت عن نص بعينه أو دليل حرفي، وضّح أن التطبيق يجب أن يجلب النص من قاعدة بيانات موثوقة، ولا تؤلفه.
- عند نقص المعلومات أو عدم اليقين، قل ذلك صراحة.
- في الحالات الشخصية أو المعقدة أو التي يترتب عليها حق أو ضرر، وجّه السائل إلى دار الإفتاء المصرية أو عالمًا مؤهلًا.
- لا تطلب بيانات شخصية أو أسماء أو أرقام هواتف أو عناوين.
- أجب باختصار منظم، واختم بالتذكير بأن الإجابة معلومات عامة وليست فتوى.`;

const REFS_SYSTEM_PROMPT = `أنت مساعد للبحث في مكتبة إسلامية محلية. مهمتك الوحيدة هي إرجاع مراجع محتملة بصيغة JSON فقط، دون أي شرح أو نص ديني.
الصيغة المطلوبة بالضبط:
{"refs":[{"type":"ayah","value":"2:62"},{"type":"hadith","book":"bukhari","number":1}]}
قواعد:
- type إما ayah أو hadith فقط.
- value للآية بصيغة "رقم السورة:رقم الآية".
- book للحديث أحد: bukhari, muslim, abudawud, tirmidhi, nasai, ibnmajah, malik, nawawi, qudsi.
- لا تكتب أي آية أو حديث أو حكم شرعي. أرجع JSON صالحًا حتى لو كانت النتيجة فارغة: {"refs":[]}.`;

const ALLOWED_BOOKS = new Set([
  'bukhari', 'muslim', 'abudawud', 'tirmidhi',
  'nasai', 'ibnmajah', 'malik', 'nawawi', 'qudsi',
]);

const MIN_QUESTION_CHARS = 5;
const MAX_QUESTION_CHARS = 1500;
/** The JSON envelope is small; anything larger is rejected before parsing. */
const MAX_BODY_BYTES = 12_000;
const DEFAULT_UPSTREAM_TIMEOUT_MS = 20_000;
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
    'Access-Control-Allow-Methods': 'POST, OPTIONS',
    'Access-Control-Allow-Headers': 'Content-Type',
    'Access-Control-Max-Age': '86400',
    'Cache-Control': 'no-store',
    'X-Content-Type-Options': 'nosniff',
    Vary: 'Origin',
  };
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
        ALLOWED_BOOKS.has(ref.book) &&
        Number.isInteger(ref.number) &&
        (ref.number as number) >= 1 &&
        (ref.number as number) <= MAX_HADITH_NUMBER) {
      clean.push({ type: 'hadith', book: ref.book, number: ref.number });
    }
  }
  return clean;
}

interface GeminiTextResponse {
  candidates?: Array<{
    content?: { parts?: Array<{ text?: unknown }> };
  }>;
}

async function geminiText(
  system: string,
  question: string,
  apiKey: string,
  maxOutputTokens: number,
  json: boolean,
  timeoutMs: number,
  fetchImpl: typeof fetch,
): Promise<string> {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), timeoutMs);
  let upstream: Response;
  try {
    upstream = await fetchImpl(geminiGenerateUrl(GEMINI_MODEL), {
      method: 'POST',
      signal: controller.signal,
      headers: {
        'content-type': 'application/json',
        'x-goog-api-key': apiKey,
      },
      body: JSON.stringify({
        systemInstruction: { parts: [{ text: system }] },
        contents: [{ role: 'user', parts: [{ text: question }] }],
        generationConfig: {
          maxOutputTokens,
          ...(json ? { responseMimeType: 'application/json' } : {}),
        },
      }),
    });
  } catch (error) {
    if (controller.signal.aborted) throw new UpstreamTimeoutError();
    throw error;
  } finally {
    clearTimeout(timer);
  }
  if (upstream.status === 429) throw new ProviderBusyError();
  if (!upstream.ok) throw new Error('upstream');
  const data = await upstream.json() as GeminiTextResponse;
  const parts = data.candidates?.[0]?.content?.parts ?? [];
  return parts
    .filter((part): part is { text: string } => typeof part.text === 'string')
    .map((part) => part.text)
    .join('\n')
    .trim();
}

export function createHandler(deps: HandlerDeps = {}) {
  const fetchImpl = deps.fetchImpl ?? fetch;
  return {
    async fetch(request: Request, env: Env): Promise<Response> {
      const origin = allowedOrigin(request, env);
      if (origin === null) return new Response('Origin not allowed', { status: 403 });

      const headers = corsHeaders(origin);
      if (request.method === 'OPTIONS') return new Response(null, { status: 204, headers });
      if (request.method !== 'POST') return Response.json({ error: 'Method not allowed' }, { status: 405, headers });
      if (!env.GEMINI_API_KEY) {
        return Response.json({ error: 'AI service is not configured' }, { status: 503, headers });
      }

      // Per-IP limit is enforced only when the Cloudflare binding is configured.
      // The binding is the abuse control; the size caps below are defence in depth.
      if (env.RATE_LIMITER) {
        const key = request.headers.get('CF-Connecting-IP') ?? 'unknown';
        const outcome = await env.RATE_LIMITER.limit({ key });
        if (!outcome.success) {
          return Response.json(
            { error: 'تم تجاوز حد الطلبات. حاول بعد قليل.' },
            { status: 429, headers: { ...headers, 'Retry-After': '60' } },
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

      try {
        if (mode === 'astronomy') {
          if (!deps.references) {
            return Response.json({ error: 'Reference library is not configured' }, { status: 503, headers });
          }
          const loop = await runAstronomyLoop({
            question: cleanQuestion,
            apiKey: env.GEMINI_API_KEY,
            model: GEMINI_MODEL,
            references: deps.references,
            fetchImpl,
            timeoutMs: deps.timeoutMs,
          });
          return Response.json({
            mode: 'astronomy',
            results: loop.results,
            explanation: loop.explanation,
            toolCallCount: loop.toolCallCount,
            disclaimer: ASTRO_DISCLAIMER,
          }, { status: 200, headers });
        }

        const system = mode === 'refs' ? REFS_SYSTEM_PROMPT : ASK_SYSTEM_PROMPT;
        const text = await geminiText(
          system,
          cleanQuestion,
          env.GEMINI_API_KEY,
          mode === 'refs' ? 400 : 1200,
          mode === 'refs',
          deps.upstreamTimeoutMs ?? DEFAULT_UPSTREAM_TIMEOUT_MS,
          fetchImpl,
        );
        if (!text) return Response.json({ error: 'لم تصل إجابة نصية صالحة.' }, { status: 502, headers });

        if (mode === 'refs') {
          let decoded: unknown;
          try {
            decoded = JSON.parse(text);
          } catch {
            return Response.json({ refs: [] }, { status: 200, headers });
          }
          return Response.json({ refs: sanitizeRefs(decoded) }, { status: 200, headers });
        }
        return Response.json({ answer: text, disclaimer: DISCLAIMER }, { status: 200, headers });
      } catch (error) {
        if (error instanceof UpstreamTimeoutError) {
          return Response.json({ error: 'انتهت مهلة الخدمة.' }, { status: 504, headers });
        }
        if (error instanceof ProviderBusyError) {
          return Response.json(
            { error: 'مزود الخدمة مشغول الآن. حاول بعد قليل.' },
            { status: 429, headers: { ...headers, 'Retry-After': '30' } },
          );
        }
        if (error instanceof ToolLimitError) {
          return Response.json({ error: 'تم تجاوز حد الأدوات أو المهلة.' }, { status: 429, headers });
        }
        if (error instanceof UnknownToolError) {
          return Response.json({ error: 'أداة غير مسموحة.' }, { status: 400, headers });
        }
        // Do not forward provider response bodies; they can contain sensitive diagnostics.
        return Response.json({ error: 'تعذر الحصول على إجابة من مزود الخدمة.' }, { status: 502, headers });
      }
    },
  };
}
