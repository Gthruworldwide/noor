import assert from 'node:assert/strict';
import { test } from 'node:test';
import { parseIngestDocuments } from '../src/ingest';
import { sourceKey, vectorIdFor } from '../src/ids';

test('parseIngestDocuments accepts {documents} and bare array', () => {
	const docs = [{ source: 'docs/a.md', text: 'hello', title: 'A' }];
	assert.deepEqual(parseIngestDocuments({ documents: docs })[0]?.source, 'docs/a.md');
	assert.deepEqual(parseIngestDocuments(docs)[0]?.title, 'A');
});

test('parseIngestDocuments rejects missing source/text + overlong', () => {
	assert.throws(() => parseIngestDocuments({ documents: [{ text: 'x' }] }));
	assert.throws(() => parseIngestDocuments({ documents: [{ source: 'a' }] }));
	assert.throws(() => parseIngestDocuments({ documents: [{ source: 'a', text: 'x'.repeat(1_000_001) }] }));
	assert.throws(() => parseIngestDocuments({ nope: true }));
});

test('parseIngestDocuments sanitizes extra metadata to scalars + safe keys', () => {
	const [doc] = parseIngestDocuments({
		documents: [
			{
				source: 'a',
				text: 'x',
				metadata: { lang: 'ar', weight: 2, flag: true, evil: { nested: 1 }, 'bad key': 'x', n: 'ok' },
			},
		],
	});
	assert.deepEqual(doc?.metadata, { lang: 'ar', weight: 2, flag: true, n: 'ok' });
});

test('vector ids are deterministic, unique per chunk, ≤64 bytes', async () => {
	const a = await vectorIdFor('docs/a.md', 0);
	const a2 = await vectorIdFor('docs/a.md', 0);
	const b = await vectorIdFor('docs/a.md', 1);
	assert.equal(a, a2);
	assert.notEqual(a, b);
	assert.equal(new TextEncoder().encode(a).length <= 64, true);
	assert.equal(a.startsWith('doc:'), true);
});

test('sourceKey stable', async () => {
	assert.equal(await sourceKey('docs/a.md'), await sourceKey('docs/a.md'));
	assert.notEqual(await sourceKey('docs/a.md'), await sourceKey('docs/b.md'));
});
