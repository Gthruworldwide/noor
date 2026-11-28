import assert from 'node:assert/strict';
import { test } from 'node:test';
import { EMBEDDING_DIMENSIONS } from '../src/config';
import { extractEmbeddings } from '../src/embed';

const vec = (n: number, fill = 0.1) => Array.from({ length: n }, () => fill);

test('extractEmbeddings reads `data` array of arrays', () => {
	const r = extractEmbeddings({ data: [vec(EMBEDDING_DIMENSIONS), vec(EMBEDDING_DIMENSIONS)] }, EMBEDDING_DIMENSIONS);
	assert.equal(r.length, 2);
	assert.equal(r[0]?.length, EMBEDDING_DIMENSIONS);
});

test('extractEmbeddings wraps a single flat vector', () => {
	const r = extractEmbeddings({ data: vec(EMBEDDING_DIMENSIONS) }, EMBEDDING_DIMENSIONS);
	assert.equal(r.length, 1);
});

test('extractEmbeddings rejects missing data', () => {
	assert.throws(() => extractEmbeddings({}, EMBEDDING_DIMENSIONS));
	assert.throws(() => extractEmbeddings(null, EMBEDDING_DIMENSIONS));
	assert.throws(() => extractEmbeddings({ data: 'nope' }, EMBEDDING_DIMENSIONS));
});

test('extractEmbeddings rejects dimension mismatch + non-finite', () => {
	assert.throws(() => extractEmbeddings({ data: [vec(EMBEDDING_DIMENSIONS - 1)] }, EMBEDDING_DIMENSIONS));
	const bad = vec(EMBEDDING_DIMENSIONS);
	bad[0] = Number.NaN;
	assert.throws(() => extractEmbeddings({ data: [bad] }, EMBEDDING_DIMENSIONS));
});
