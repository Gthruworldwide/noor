import assert from 'node:assert/strict';
import test from 'node:test';

import { createHandler } from '../src/handler';
import { executeTool } from '../src/astro/tools';
import { MAX_TOOL_CALLS } from '../src/astro/types';

const env = {
  GEMINI_API_KEY: 'test-key',
  ALLOWED_ORIGINS: '',
};

const references = {
  'pair-longitude': 'تعريف فرق خط الطول الإكليلي.',
  elongation: 'تعريف الاستطالة.',
};

const request = (body: unknown) => new Request('https://example.test/ask', {
  method: 'POST',
  headers: { 'content-type': 'application/json' },
  body: JSON.stringify(body),
});

interface GeminiRequestBody {
  systemInstruction?: { parts?: Array<{ text?: string }> };
  contents?: Array<{ role?: string; parts?: Array<Record<string, unknown>> }>;
  generationConfig?: { responseMimeType?: string; maxOutputTokens?: number };
  tools?: Array<{
    functionDeclarations?: Array<{
      name: string;
      description?: string;
      parameters?: Record<string, unknown>;
    }>;
  }>;
}

const bodyOf = (init?: RequestInit): GeminiRequestBody =>
  JSON.parse(String(init?.body ?? '{}')) as GeminiRequestBody;

const textPart = (text: string) => ({ text });

const functionCall = (name: string, args: Record<string, unknown> = {}, id?: string) => ({
  functionCall: { name, args, ...(id ? { id } : {}) },
});

const gemini = (parts: unknown[], finishReason = 'STOP') => new Response(JSON.stringify({
  candidates: [{ content: { role: 'model', parts }, finishReason }],
}), { status: 200, headers: { 'content-type': 'application/json' } });

test('rejects a tool that is not on the whitelist without executing it', async () => {
  let calls = 0;
  const handler = createHandler({
    references,
    fetchImpl: async () => {
      calls += 1;
      return gemini([functionCall('delete_file', {}, 'u1')]);
    },
  });
  const response = await handler.fetch(request({ question: 'أين المريخ اليوم؟', mode: 'astronomy' }), env);
  assert.equal(response.status, 400);
  assert.equal(calls, 1);
  assert.match((await response.json() as { error: string }).error, /غير مسموحة/);
});

test('never executes more than eight tools per question', async () => {
  let calls = 0;
  const handler = createHandler({
    references,
    fetchImpl: async () => {
      calls += 1;
      return gemini([functionCall('lookup_reference', { topic: 'pair-longitude' }, `u${calls}`)]);
    },
  });
  const response = await handler.fetch(request({ question: 'اشرح الاستطالة', mode: 'astronomy' }), env);
  assert.equal(response.status, 429);
  assert.equal(calls, MAX_TOOL_CALLS + 1);
  const body = await response.json() as { error: string };
  assert.match(body.error, /حد الأدوات/);
});

test('body_position reports the Sun on the ecliptic of date, not a double rotation', () => {
  const outcome = executeTool('body_position', { body: 'Sun', date: '2027-03-10' }, references);
  assert.equal(outcome.ok, true);
  if (!outcome.ok) return;
  const latitude = outcome.raw.eclipticLatitudeDeg as number;
  const longitude = outcome.raw.eclipticLongitudeDeg as number;
  assert.ok(Math.abs(latitude) < 0.01, `Sun latitude was ${latitude}`);
  assert.ok(Math.abs(longitude - 349.19) < 1, `Sun longitude was ${longitude}`);
});

test('rejects dates outside 1900–2100 before calling the calculation library', async () => {
  const outcome = executeTool('body_position', { body: 'Mars', date: '1899-12-31' }, references);
  assert.equal(outcome.ok, false);
  if (!outcome.ok) assert.match(outcome.error, /1900 and 2100/);

  let sawError = false;
  let requests = 0;
  const handler = createHandler({
    references,
    fetchImpl: async (_url, init) => {
      requests += 1;
      if (requests === 1) {
        return gemini([functionCall('body_position', { body: 'Mars', date: '1899-12-31' }, 'bad-date')]);
      }
      const last = bodyOf(init).contents?.at(-1);
      const responseParts = last?.role === 'function' ? (last.parts ?? []) : [];
      if (responseParts.some((part) => {
        const functionResponse = part.functionResponse as {
          response?: { error?: unknown };
        } | undefined;
        return String(functionResponse?.response?.error ?? '').includes('1900 and 2100');
      })) sawError = true;
      return gemini([textPart('لا أعلم')]);
    },
  });
  const response = await handler.fetch(request({
    question: 'موضع المريخ في 31 ديسمبر 1899؟',
    mode: 'astronomy',
  }), env);
  assert.equal(response.status, 200);
  assert.equal(sawError, true);
  const body = await response.json() as { results: unknown[] };
  assert.deepEqual(body.results, []);
});

test('returns a calculation table whose numbers come from astronomy-engine', async () => {
  const handler = createHandler({
    references,
    fetchImpl: async () => gemini([textPart('هذه أربعة فصول.')]),
  });
  // Drive one real tool through the same registry used by the loop.
  const seasons = executeTool('seasons', { year: 2027 }, references);
  assert.equal(seasons.ok, true);
  if (!seasons.ok) return;
  assert.match(String(seasons.raw.marchEquinoxUtc), /^2027-03-/);
  assert.equal(seasons.reference.topic, 'seasons');

  const response = await handler.fetch(request({ question: 'متى الاعتدال الربيعي؟', mode: 'astronomy' }), env);
  const body = await response.json() as { disclaimer: string };
  assert.equal(body.disclaimer, 'معلومات فلكية تعليمية، وليست تنبؤًا');
});

test('uses the Gemini key header and pinned gemini-2.5-flash endpoint in ask mode', async () => {
  let url = '';
  let init: RequestInit | undefined;
  const handler = createHandler({
    fetchImpl: async (input, requestInit) => {
      url = String(input);
      init = requestInit;
      return gemini([textPart('معلومات عامة.')]);
    },
  });
  const response = await handler.fetch(request({ question: 'ما حكم الصوم؟' }), env);
  assert.equal(response.status, 200);
  assert.equal(
    url,
    'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent',
  );
  assert.equal(new Headers(init?.headers).get('x-goog-api-key'), 'test-key');
  const body = bodyOf(init);
  assert.match(body.systemInstruction?.parts?.[0]?.text ?? '', /لا تصدر فتوى/);
  assert.equal(body.generationConfig?.responseMimeType, undefined);
});

test('refs mode enables JSON MIME and still sanitizes suggested references', async () => {
  let init: RequestInit | undefined;
  const handler = createHandler({
    fetchImpl: async (_url, requestInit) => {
      init = requestInit;
      return gemini([textPart(JSON.stringify({
        refs: [
          { type: 'ayah', value: '2:62' },
          { type: 'hadith', book: 'bukhari', number: 1 },
          { type: 'ayah', value: 'not-a-reference' },
        ],
      }))]);
    },
  });
  const response = await handler.fetch(request({ question: 'دلّني على مرجع', mode: 'refs' }), env);
  assert.equal(response.status, 200);
  assert.equal(bodyOf(init).generationConfig?.responseMimeType, 'application/json');
  assert.deepEqual((await response.json() as { refs: unknown[] }).refs, [
    { type: 'ayah', value: '2:62' },
    { type: 'hadith', book: 'bukhari', number: 1 },
  ]);
});

test('astronomy mode exposes all 25 verified tools as Gemini function declarations', async () => {
  let init: RequestInit | undefined;
  const handler = createHandler({
    references,
    fetchImpl: async (_url, requestInit) => {
      init = requestInit;
      return gemini([textPart('حسنت.')]);
    },
  });
  const response = await handler.fetch(request({ question: 'اشرح الاستطالة', mode: 'astronomy' }), env);
  assert.equal(response.status, 200);
  const declarations = bodyOf(init).tools?.[0]?.functionDeclarations ?? [];
  assert.equal(declarations.length, 25);
  assert.ok(declarations.some((tool) => tool.name === 'formula_islamic_qibla_bearing'));
  assert.ok(!declarations.some((tool) => tool.name === 'formula_astronomy_greatest_elongation'));
  const qibla = declarations.find((tool) => tool.name === 'formula_islamic_qibla_bearing');
  assert.ok(qibla);
  assert.equal(JSON.stringify(qibla.parameters).includes('additionalProperties'), false);
});

test('deterministic tool results return to Gemini as functionResponse parts', async () => {
  const bodies: GeminiRequestBody[] = [];
  const handler = createHandler({
    references,
    fetchImpl: async (_url, init) => {
      bodies.push(bodyOf(init));
      if (bodies.length === 1) {
        return gemini([functionCall('lookup_reference', { topic: 'elongation' }, 'fc-1')]);
      }
      return gemini([textPart('تمّت القراءة.')]);
    },
  });
  const response = await handler.fetch(request({ question: 'اشرح الاستطالة', mode: 'astronomy' }), env);
  assert.equal(response.status, 200);
  assert.equal(bodies[1].contents?.[1]?.role, 'model');
  const roundTrip = bodies[1].contents?.at(-1);
  assert.equal(roundTrip?.role, 'function');
  const functionResponse = roundTrip?.parts?.[0]?.functionResponse as {
    name?: string;
    id?: string;
    response?: { raw?: Record<string, unknown> };
  } | undefined;
  assert.equal(functionResponse?.name, 'lookup_reference');
  assert.equal(functionResponse?.id, 'fc-1');
  assert.equal(functionResponse?.response?.raw?.topic, 'elongation');
  const body = await response.json() as { results: Array<{ callId: string; tool: string }> };
  assert.equal(body.results[0]?.callId, 'fc-1');
  assert.equal(body.results[0]?.tool, 'lookup_reference');
});

test('rejects a body over the byte cap even without a Content-Length header', async () => {
  let upstreamCalls = 0;
  const handler = createHandler({
    fetchImpl: async () => {
      upstreamCalls += 1;
      return gemini([textPart('x')]);
    },
  });
  const chunk = new TextEncoder().encode('{"question":"' + 'ا'.repeat(4_000) + '"}');
  const body = new ReadableStream<Uint8Array>({
    start(controller) {
      for (let index = 0; index < 4; index += 1) controller.enqueue(chunk);
      controller.close();
    },
  });
  const oversized = new Request('https://example.test/ask', {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body,
    duplex: 'half',
  } as RequestInit);
  const response = await handler.fetch(oversized, env);
  assert.equal(response.status, 413);
  assert.equal(upstreamCalls, 0);
});

test('rejects an unknown mode instead of silently charging ask mode', async () => {
  let upstreamCalls = 0;
  const handler = createHandler({
    fetchImpl: async () => {
      upstreamCalls += 1;
      return gemini([textPart('x')]);
    },
  });
  const response = await handler.fetch(request({ question: 'سؤال صالح الطول', mode: 'fatwa' }), env);
  assert.equal(response.status, 400);
  assert.equal((await response.json() as { error: string }).error, 'Unknown mode');
  assert.equal(upstreamCalls, 0);
});

test('rejects control characters and whitespace-padded questions', async () => {
  let upstreamCalls = 0;
  const handler = createHandler({
    fetchImpl: async () => {
      upstreamCalls += 1;
      return gemini([textPart('x')]);
    },
  });
  const control = await handler.fetch(request({ question: 'سؤال\u0000فيه تحكم' }), env);
  assert.equal(control.status, 400);
  const padded = await handler.fetch(request({ question: `${' '.repeat(2_000)}ح${' '.repeat(2_000)}` }), env);
  assert.equal(padded.status, 400);
  assert.equal(upstreamCalls, 0);
});

test('drops references outside the structural ayah/hadith bounds', async () => {
  const handler = createHandler({
    fetchImpl: async () => gemini([textPart(JSON.stringify({
      refs: [
        { type: 'ayah', value: '114:6' },
        { type: 'ayah', value: '115:1' },
        { type: 'ayah', value: '2:287' },
        { type: 'ayah', value: '0:1' },
        { type: 'hadith', book: 'bukhari', number: 1 },
        { type: 'hadith', book: 'bukhari', number: 0 },
        { type: 'hadith', book: 'bukhari', number: 100_001 },
        { type: 'hadith', book: 'unknown', number: 1 },
      ],
    }))]),
  });
  const response = await handler.fetch(request({ question: 'دلّني على مرجع', mode: 'refs' }), env);
  assert.equal(response.status, 200);
  assert.deepEqual((await response.json() as { refs: unknown[] }).refs, [
    { type: 'ayah', value: '114:6' },
    { type: 'hadith', book: 'bukhari', number: 1 },
  ]);
});

test('returns 504 when the provider does not answer before the deadline', async () => {
  const handler = createHandler({
    upstreamTimeoutMs: 5,
    fetchImpl: (_url, init) => new Promise<Response>((_resolve, reject) => {
      init?.signal?.addEventListener('abort', () => reject(new Error('aborted')));
    }),
  });
  const response = await handler.fetch(request({ question: 'ما حكم الصوم؟' }), env);
  assert.equal(response.status, 504);
  assert.match((await response.json() as { error: string }).error, /مهلة/);
});

test('maps a provider 429 to a retryable 429 without exposing the body', async () => {
  const handler = createHandler({
    fetchImpl: async () => new Response('quota details', { status: 429 }),
  });
  const response = await handler.fetch(request({ question: 'ما حكم الصوم؟' }), env);
  assert.equal(response.status, 429);
  assert.equal(response.headers.get('retry-after'), '30');
  assert.equal((await response.text()).includes('quota details'), false);
});

test('maps an astronomy deadline abort to a tool-limit 429', async () => {
  const handler = createHandler({
    references,
    timeoutMs: 5,
    fetchImpl: (_url, init) => new Promise<Response>((_resolve, reject) => {
      init?.signal?.addEventListener('abort', () => reject(new Error('aborted')));
    }),
  });
  const response = await handler.fetch(request({
    question: 'متى الاعتدال الربيعي؟',
    mode: 'astronomy',
  }), env);
  assert.equal(response.status, 429);
  assert.match((await response.json() as { error: string }).error, /حد الأدوات/);
});

test('enforces the per-IP rate limiter when the binding is configured', async () => {
  let upstreamCalls = 0;
  let seenKey = '';
  const handler = createHandler({
    fetchImpl: async () => {
      upstreamCalls += 1;
      return gemini([textPart('معلومات عامة.')]);
    },
  });
  const blockedEnv = {
    ...env,
    RATE_LIMITER: {
      limit: async ({ key }: { key: string }) => {
        seenKey = key;
        return { success: false };
      },
    },
  };
  const blocked = await handler.fetch(new Request('https://example.test/ask', {
    method: 'POST',
    headers: { 'content-type': 'application/json', 'CF-Connecting-IP': '203.0.113.7' },
    body: JSON.stringify({ question: 'ما حكم الصوم؟' }),
  }), blockedEnv);
  assert.equal(blocked.status, 429);
  assert.equal(blocked.headers.get('retry-after'), '60');
  assert.equal(seenKey, '203.0.113.7');
  assert.equal(upstreamCalls, 0);

  const allowedEnv = { ...env, RATE_LIMITER: { limit: async () => ({ success: true }) } };
  const allowed = await handler.fetch(request({ question: 'ما حكم الصوم؟' }), allowedEnv);
  assert.equal(allowed.status, 200);
  assert.equal(upstreamCalls, 1);
});

test('sets no-store on successful answers and keeps disallowed origins blocked', async () => {
  const handler = createHandler({
    fetchImpl: async () => gemini([textPart('معلومات عامة.')]),
  });
  const response = await handler.fetch(request({ question: 'ما حكم الصوم؟' }), env);
  assert.equal(response.status, 200);
  assert.equal(response.headers.get('cache-control'), 'no-store');
  assert.equal(response.headers.get('x-content-type-options'), 'nosniff');

  const foreign = await handler.fetch(new Request('https://example.test/ask', {
    method: 'POST',
    headers: { 'content-type': 'application/json', Origin: 'https://evil.example' },
    body: JSON.stringify({ question: 'ما حكم الصوم؟' }),
  }), { ...env, ALLOWED_ORIGINS: 'https://app.example' });
  assert.equal(foreign.status, 403);
});
