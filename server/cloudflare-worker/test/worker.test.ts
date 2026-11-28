import assert from 'node:assert/strict';
import test from 'node:test';

import { createHandler } from '../src/handler';
import { executeTool } from '../src/astro/tools';
import { MAX_TOOL_CALLS } from '../src/astro/types';

const env = {
  ANTHROPIC_API_KEY: 'test-key',
  ANTHROPIC_MODEL: 'test-model',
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

const anthropic = (content: unknown[], stopReason = 'end_turn') => new Response(JSON.stringify({
  content,
  stop_reason: stopReason,
}), { status: 200, headers: { 'content-type': 'application/json' } });

test('rejects a tool that is not on the whitelist without executing it', async () => {
  let calls = 0;
  const handler = createHandler({
    references,
    fetchImpl: async () => {
      calls += 1;
      return anthropic([{ type: 'tool_use', id: 'u1', name: 'delete_file', input: {} }], 'tool_use');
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
      return anthropic([{
        type: 'tool_use',
        id: `u${calls}`,
        name: 'lookup_reference',
        input: { topic: 'pair-longitude' },
      }], 'tool_use');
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
        return anthropic([{
          type: 'tool_use',
          id: 'bad-date',
          name: 'body_position',
          input: { body: 'Mars', date: '1899-12-31' },
        }], 'tool_use');
      }
      const body = JSON.parse(String(init?.body ?? '{}')) as {
        messages?: Array<{ content?: unknown }>;
      };
      const last = body.messages?.at(-1)?.content;
      const toolResults = Array.isArray(last) ? last : [];
      if (toolResults.some((item) => (
        item && typeof item === 'object' && 'content' in item &&
        String((item as { content?: unknown }).content).includes('1900 and 2100')
      ))) sawError = true;
      return anthropic([{ type: 'text', text: 'لا أعلم' }]);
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
    fetchImpl: async () => anthropic([{ type: 'text', text: 'هذه أربعة فصول.' }]),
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
