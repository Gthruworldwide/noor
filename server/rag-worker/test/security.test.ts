import assert from 'node:assert/strict';
import { test } from 'node:test';
import { allowedOrigin, normalizeQuestion, parseJson, readBodyWithLimit, timingSafeEqual } from '../src/security';

test('normalizeQuestion collapses whitespace, trims, bounds length', () => {
	assert.equal(normalizeQuestion('  hello   world \n', 1, 100), 'hello world');
	assert.equal(normalizeQuestion('', 1, 100), null);
	assert.equal(normalizeQuestion('a', 1, 100), 'a');
	assert.equal(normalizeQuestion('x'.repeat(101), 1, 100), null);
	assert.equal(normalizeQuestion('bad\u0000char', 1, 100), null);
});

test('timingSafeEqual', async () => {
	assert.equal(await timingSafeEqual('secret', 'secret'), true);
	assert.equal(await timingSafeEqual('secret', 'Secret'), false);
	assert.equal(await timingSafeEqual('secret', 'secret2'), false);
	assert.equal(await timingSafeEqual('', ''), true);
});

test('parseJson safe', () => {
	assert.deepEqual(parseJson('{"a":1}'), { a: 1 });
	assert.equal(parseJson('not json'), null);
	assert.equal(parseJson(''), null);
});

test('readBodyWithLimit returns null on overflow, reads under limit', async () => {
	const ok = new Request('http://x', { method: 'POST', body: 'hello' });
	assert.equal(await readBodyWithLimit(ok, 100), 'hello');
	const big = new Request('http://x', { method: 'POST', body: 'x'.repeat(1000) });
	assert.equal(await readBodyWithLimit(big, 100), null);
	const empty = new Request('http://x', { method: 'POST' });
	assert.equal(await readBodyWithLimit(empty, 100), '');
});

test('allowedOrigin', () => {
	const withOrigin = (origin?: string) =>
		new Request('http://x', origin ? { headers: { Origin: origin } } : {});
	assert.equal(allowedOrigin(withOrigin(), 'https://a.com'), '*'); // no Origin -> native
	assert.equal(allowedOrigin(withOrigin('https://a.com'), 'https://a.com, https://b.com'), 'https://a.com');
	assert.equal(allowedOrigin(withOrigin('https://evil.com'), 'https://a.com'), null);
	assert.equal(allowedOrigin(withOrigin('https://a.com'), ''), null);
});
