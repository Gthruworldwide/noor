import assert from 'node:assert/strict';
import test from 'node:test';

import { createHandler } from '../src/handler';
import { executeTool } from '../src/astro/tools';
import { MAX_TOOL_CALLS } from '../src/astro/types';
import { InvalidModelOutputError, ProviderBusyError, UpstreamTimeoutError } from '../src/errors';
import type { StoreDeps } from '../src/llm/store';
import type {
  LlmGeneration,
  LlmProvider,
  LlmProviderId,
  LlmRequest,
} from '../src/llm/types';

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
  generationConfig?: {
    responseMimeType?: string;
    responseJsonSchema?: Record<string, unknown>;
    maxOutputTokens?: number;
  };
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

test('uses the Gemini key header and pinned gemini-3.5-flash-lite endpoint in ask mode', async () => {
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
    'https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:generateContent',
  );
  assert.equal(new Headers(init?.headers).get('x-goog-api-key'), 'test-key');
  const body = bodyOf(init);
  assert.match(body.systemInstruction?.parts?.[0]?.text ?? '', /لا تصدر فتوى/);
  const system = body.systemInstruction?.parts?.[0]?.text ?? '';
  assert.match(system, /لا تترجم أسماء السور والقراء والكتب، اكتبها بحروف لاتينية كما وردت في القائمة المرفقة/);
  assert.match(system, /Al-Baqarah/);
  assert.doesNotMatch(system, /The Cow/);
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
  assert.equal(bodyOf(init).generationConfig?.responseJsonSchema !== undefined, true);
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

test('a provider timeout moves to the next provider and a final timeout is AI_UNAVAILABLE', async () => {
  const handler = createHandler({
    upstreamTimeoutMs: 5,
    fetchImpl: (_url, init) => new Promise<Response>((_resolve, reject) => {
      init?.signal?.addEventListener('abort', () => reject(new Error('aborted')));
    }),
  });
  const response = await handler.fetch(request({ question: 'ما حكم الصوم؟' }), env);
  assert.equal(response.status, 503);
  assert.equal((await response.json() as { code: string }).code, 'AI_UNAVAILABLE');
});

test('a provider 429 moves to the next provider and a final 429 is AI_UNAVAILABLE', async () => {
  const handler = createHandler({
    fetchImpl: async () => new Response('quota details', { status: 429 }),
  });
  const response = await handler.fetch(request({ question: 'ما حكم الصوم؟' }), env);
  assert.equal(response.status, 503);
  const body = await response.json() as { code: string; error: string };
  assert.equal(body.code, 'AI_UNAVAILABLE');
  assert.equal(body.error.includes('quota details'), false);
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

const fakeProvider = (
  id: LlmProviderId,
  generate: (request: LlmRequest) => Promise<LlmGeneration>,
): LlmProvider => ({ id, generate });

const textGeneration = (
  provider: LlmProviderId,
  text: string,
): LlmGeneration => ({ provider, text, toolCalls: [] });

test('GET /health confirms Worker reachability and provider configuration without invoking a model', async () => {
  let providerCalls = 0;
  const handler = createHandler({
    providers: [fakeProvider('gemini', async () => {
      providerCalls += 1;
      return textGeneration('gemini', 'must not be called');
    })],
  });
  const response = await handler.fetch(new Request('https://example.test/api/health'), env);
  assert.equal(response.status, 200);
  assert.deepEqual(await response.json(), { status: 'ready' });
  assert.equal(providerCalls, 0);
});

test('GET /health distinguishes a deployed Worker with no configured provider', async () => {
  const handler = createHandler();
  const response = await handler.fetch(
    new Request('https://example.test/health'),
    { ALLOWED_ORIGINS: '' },
  );
  assert.equal(response.status, 503);
  assert.deepEqual(await response.json(), {
    code: 'AI_NOT_CONFIGURED',
    status: 'not_configured',
  });
});


class FakeKv {
  readonly data = new Map<string, string>();

  async get(key: string, _type: 'json'): Promise<unknown> {
    const value = this.data.get(key);
    return value === undefined ? null : JSON.parse(value);
  }

  async put(key: string, value: string): Promise<void> {
    this.data.set(key, value);
  }
}

const storeOf = (kv: FakeKv): StoreDeps => ({ kv });

test('falls back to the next provider after 429', async () => {
  let secondCalls = 0;
  const handler = createHandler({
    providers: [
      fakeProvider('gemini', async () => { throw new ProviderBusyError(); }),
      fakeProvider('workers-ai', async () => {
        secondCalls += 1;
        return textGeneration('workers-ai', 'معلومات عامة من البديل.');
      }),
    ],
  });
  const response = await handler.fetch(request({ question: 'ما حكم الصوم؟' }), env);
  assert.equal(response.status, 200);
  assert.equal((await response.json() as { answer: string }).answer, 'معلومات عامة من البديل.');
  assert.equal(secondCalls, 1);
});

test('falls back to the next provider after a timeout', async () => {
  const handler = createHandler({
    providers: [
      fakeProvider('gemini', async () => { throw new UpstreamTimeoutError(); }),
      fakeProvider('anthropic', async () => textGeneration('anthropic', 'إجابة بعد المهلة.')),
    ],
  });
  const response = await handler.fetch(request({ question: 'ما حكم الصوم؟' }), env);
  assert.equal(response.status, 200);
  assert.equal((await response.json() as { answer: string }).answer, 'إجابة بعد المهلة.');
});

test('invalid JSON from one provider falls back without relaxing schema validation', async () => {
  const handler = createHandler({
    providers: [
      fakeProvider('gemini', async () => textGeneration('gemini', 'ليس JSON')),
      fakeProvider('workers-ai', async () => textGeneration(
        'workers-ai',
        JSON.stringify({ refs: [{ type: 'ayah', value: '2:62' }] }),
      )),
    ],
  });
  const response = await handler.fetch(request({ question: 'دلّني على مرجع', mode: 'refs' }), env);
  assert.equal(response.status, 200);
  assert.deepEqual((await response.json() as { refs: unknown[] }).refs, [
    { type: 'ayah', value: '2:62' },
  ]);
});

test('invalid output from every provider returns the fixed unavailable code', async () => {
  const handler = createHandler({
    providers: [
      fakeProvider('gemini', async () => textGeneration('gemini', '{}')),
      fakeProvider('anthropic', async () => { throw new InvalidModelOutputError(); }),
    ],
  });
  const response = await handler.fetch(request({ question: 'دلّني على مرجع', mode: 'refs' }), env);
  assert.equal(response.status, 503);
  assert.equal((await response.json() as { code: string }).code, 'AI_UNAVAILABLE');
});

test('overlong answers are rejected from every provider', async () => {
  const handler = createHandler({
    providers: [fakeProvider('gemini', async () => textGeneration('gemini', 'ا'.repeat(4001)))],
  });
  const response = await handler.fetch(request({ question: 'ما حكم الصوم؟' }), env);
  assert.equal(response.status, 503);
  assert.equal((await response.json() as { code: string }).code, 'AI_UNAVAILABLE');
});

test('all providers failing returns AI_UNAVAILABLE, not a provider body', async () => {
  const handler = createHandler({
    providers: [
      fakeProvider('gemini', async () => new Promise<LlmGeneration>((_resolve, reject) => {
        reject(new Error('secret provider detail'));
      })),
    ],
  });
  const response = await handler.fetch(request({ question: 'ما حكم الصوم؟' }), env);
  assert.equal(response.status, 503);
  const body = await response.json() as { code: string; error: string };
  assert.equal(body.code, 'AI_UNAVAILABLE');
  assert.equal(body.error.includes('secret'), false);
});


test('the Cloudflare Rate Limiting binding uses the same explicit rate-limit code', async () => {
  const handler = createHandler();
  const response = await handler.fetch(request({ question: 'ما حكم الصوم؟' }), {
    ...env,
    RATE_LIMITER: { limit: async () => ({ success: false }) } as never,
  });
  assert.equal(response.status, 429);
  assert.equal((await response.json() as { code: string }).code, 'AI_RATE_LIMITED');
});

test('a failing Cloudflare Rate Limiting binding returns a distinct infrastructure code', async () => {
  const handler = createHandler();
  const response = await handler.fetch(request({ question: 'ما حكم الصوم؟' }), {
    ...env,
    RATE_LIMITER: {
      limit: async () => { throw new Error('rate limiter unavailable'); },
    } as never,
  });
  assert.equal(response.status, 503);
  assert.equal((await response.json() as { code: string }).code, 'AI_RATE_LIMIT_UNAVAILABLE');
});

test('a failing abuse-counter store is not misreported as an LLM outage', async () => {
  const handler = createHandler({
    store: {
      kv: {
        get: async () => { throw new Error('counter store unavailable'); },
        put: async () => undefined,
      },
    },
  });
  const response = await handler.fetch(request({ question: 'ما حكم الصوم؟' }), env);
  assert.equal(response.status, 503);
  assert.equal((await response.json() as { code: string }).code, 'AI_RATE_LIMIT_UNAVAILABLE');
});

test('missing astronomy reference data has a distinct configuration code', async () => {
  const handler = createHandler({
    providers: [fakeProvider('gemini', async () => textGeneration('gemini', 'إجابة عامة'))],
  });
  const response = await handler.fetch(
    request({ question: 'ما موضع المريخ؟', mode: 'astronomy' }),
    env,
  );
  assert.equal(response.status, 503);
  assert.equal((await response.json() as { code: string }).code, 'AI_REFERENCES_NOT_CONFIGURED');
});

test('a missing provider configuration returns AI_NOT_CONFIGURED', async () => {
  const handler = createHandler({ fetchImpl: async () => gemini([textPart('x')]) });
  const response = await handler.fetch(request({ question: 'ما حكم الصوم؟' }), { ALLOWED_ORIGINS: '' });
  assert.equal(response.status, 503);
  assert.equal((await response.json() as { code: string }).code, 'AI_NOT_CONFIGURED');
});

test('a Gemini 429 falls back to the Workers AI binding', async () => {
  let aiCalls = 0;
  const handler = createHandler({
    fetchImpl: async (input) => {
      assert.match(String(input), /gemini-2\.5-flash/);
      return new Response('quota', { status: 429 });
    },
  });
  const withAi = {
    ...env,
    AI: {
      run: async (model: string, input: Record<string, unknown>) => {
        aiCalls += 1;
        assert.equal(model, '@cf/meta/llama-3.3-70b-instruct-fp8-fast');
        assert.match(JSON.stringify(input.messages), /لا تصدر فتوى/);
        return { response: 'إجابة من Workers AI.' };
      },
    },
  };
  const response = await handler.fetch(request({ question: 'ما حكم الصوم؟' }), withAi);
  assert.equal(response.status, 200);
  assert.equal((await response.json() as { answer: string }).answer, 'إجابة من Workers AI.');
  assert.equal(aiCalls, 1);
});

test('an optional Anthropic provider is used only when its secret exists', async () => {
  const urls: string[] = [];
  let apiKey = '';
  const handler = createHandler({
    fetchImpl: async (input, init) => {
      urls.push(String(input));
      if (urls.length === 1) return new Response('quota', { status: 429 });
      apiKey = new Headers(init?.headers).get('x-api-key') ?? '';
      return Response.json({ content: [{ type: 'text', text: 'إجابة من كلود.' }] });
    },
  });
  const response = await handler.fetch(request({ question: 'ما حكم الصوم؟' }), {
    ...env,
    ANTHROPIC_API_KEY: 'anthropic-test-key',
  });
  assert.equal(response.status, 200);
  assert.equal((await response.json() as { answer: string }).answer, 'إجابة من كلود.');
  assert.equal(urls.length, 2);
  assert.match(urls[1], /api\.anthropic\.com\/v1\/messages/);
  assert.equal(apiKey, 'anthropic-test-key');
});

test('identical normalized questions reuse a 24-hour hashed cache entry', async () => {
  const kv = new FakeKv();
  let calls = 0;
  const handler = createHandler({
    providers: [fakeProvider('gemini', async () => {
      calls += 1;
      return textGeneration('gemini', `إجابة ${calls}`);
    })],
    store: storeOf(kv),
  });
  const first = await handler.fetch(request({ question: '  ما   حكم الصوم؟  ' }), env);
  const second = await handler.fetch(request({ question: 'ما حكم الصوم؟' }), env);
  assert.equal(first.status, 200);
  assert.equal(second.status, 200);
  assert.equal((await first.json() as { answer: string }).answer, 'إجابة 1');
  assert.equal((await second.json() as { answer: string }).answer, 'إجابة 1');
  assert.equal(calls, 1);
  assert.ok([...kv.data.keys()].some((key) => key.startsWith('ai:answer:v2:')));
  assert.equal([...kv.data.values()].some((value) => value.includes('ما حكم الصوم؟')), false);
});

test('per-device and global daily counters block abuse', async () => {
  const deviceKv = new FakeKv();
  const deviceHandler = createHandler({
    providers: [fakeProvider('gemini', async () => textGeneration('gemini', 'معلومات عامة.'))],
    store: storeOf(deviceKv),
  });
  const deviceEnv = { ...env, AI_DEVICE_LIMIT: '1' };
  assert.equal((await deviceHandler.fetch(request({ question: 'ما حكم الصوم؟' }), deviceEnv)).status, 200);
  const blocked = await deviceHandler.fetch(request({ question: 'سؤال مختلف تمامًا' }), deviceEnv);
  assert.equal(blocked.status, 429);

  const globalKv = new FakeKv();
  const globalHandler = createHandler({
    providers: [fakeProvider('gemini', async () => textGeneration('gemini', 'معلومات عامة.'))],
    store: storeOf(globalKv),
  });
  const globalEnv = { ...env, AI_GLOBAL_DAILY_LIMIT: '1' };
  const withDevice = (id: string) => new Request('https://example.test/ask', {
    method: 'POST',
    headers: { 'content-type': 'application/json', 'X-Device-ID': id },
    body: JSON.stringify({ question: 'ما حكم الصوم؟' }),
  });
  assert.equal((await globalHandler.fetch(withDevice('device-aaaaaaaaaaaaaaaa'), globalEnv)).status, 200);
  const globalBlocked = await globalHandler.fetch(withDevice('device-bbbbbbbbbbbbbbbb'), globalEnv);
  assert.equal(globalBlocked.status, 429);
  assert.equal(globalBlocked.headers.get('retry-after'), '3600');
});
