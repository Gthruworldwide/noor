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

export type Mode = 'ask' | 'refs' | 'astronomy';

export interface HandlerDeps {
  fetchImpl?: typeof fetch;
  references?: ReferenceStore;
  timeoutMs?: number;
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

function corsHeaders(origin: string): HeadersInit {
  return {
    'Access-Control-Allow-Origin': origin,
    'Access-Control-Allow-Methods': 'POST, OPTIONS',
    'Access-Control-Allow-Headers': 'Content-Type',
    'Access-Control-Max-Age': '86400',
    Vary: 'Origin',
  };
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
    if (ref.type === 'ayah' &&
        typeof ref.value === 'string' &&
        /^\d{1,3}:\d{1,3}$/.test(ref.value)) {
      clean.push({ type: 'ayah', value: ref.value });
    } else if (ref.type === 'hadith' &&
        typeof ref.book === 'string' &&
        ALLOWED_BOOKS.has(ref.book) &&
        Number.isInteger(ref.number)) {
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
  fetchImpl: typeof fetch,
): Promise<string> {
  const upstream = await fetchImpl(geminiGenerateUrl(GEMINI_MODEL), {
    method: 'POST',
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

      const contentLength = Number(request.headers.get('Content-Length') ?? '0');
      if (contentLength > 12_000) return Response.json({ error: 'Request too large' }, { status: 413, headers });

      let body: unknown;
      try {
        body = await request.json();
      } catch {
        return Response.json({ error: 'Invalid JSON' }, { status: 400, headers });
      }
      const payload = (body ?? {}) as { question?: unknown; mode?: unknown };
      const question = payload.question;
      if (typeof question !== 'string' || question.trim().length < 5 || question.trim().length > 1500) {
        return Response.json({ error: 'Question must be between 5 and 1500 characters' }, { status: 400, headers });
      }
      const mode: Mode = payload.mode === 'refs'
        ? 'refs'
        : payload.mode === 'astronomy'
          ? 'astronomy'
          : 'ask';
      const cleanQuestion = question.trim();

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
