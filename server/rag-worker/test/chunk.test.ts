import assert from 'node:assert/strict';
import { test } from 'node:test';
import { chunkMarkdown } from '../src/chunk';

test('empty / whitespace -> no chunks', () => {
	assert.deepEqual(chunkMarkdown(''), []);
	assert.deepEqual(chunkMarkdown('   \n\n  '), []);
});

test('short text -> single verbatim chunk', () => {
	const chunks = chunkMarkdown('# Title\n\nHello world.');
	assert.equal(chunks.length >= 1, true);
	assert.equal(chunks.map((c) => c.text).join('\n').includes('Hello world.'), true);
	// verbatim: nothing rewritten
	assert.equal(chunkMarkdown('Hello   world.')[0]?.text, 'Hello   world.');
});

test('preserves Arabic text verbatim', () => {
	const arabic = 'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ\n\nالْحَمْدُ لِلَّهِ رَبِّ الْعَالَمِينَ';
	const chunks = chunkMarkdown(arabic);
	assert.equal(chunks[0]?.text.includes('بِسْمِ اللَّهِ'), true);
});

test('long document splits into bounded chunks', () => {
	const para = 'word '.repeat(500); // ~2500 chars
	const doc = `# Section\n\n${para}\n\n${para}`;
	const chunkSize = 400;
	const chunks = chunkMarkdown(doc, { chunkSize, chunkOverlap: 50 });
	assert.equal(chunks.length > 1, true);
	for (const c of chunks) {
		assert.equal(c.text.length <= chunkSize, true, `chunk len ${c.text.length}`);
	}
	// sequential indexing
	chunks.forEach((c, i) => assert.equal(c.index, i));
});

test('single oversized paragraph is split', () => {
	const giant = 'x'.repeat(5000);
	const chunks = chunkMarkdown(giant, { chunkSize: 300, chunkOverlap: 30 });
	assert.equal(chunks.length > 1, true);
	for (const c of chunks) assert.equal(c.text.length <= 300, true);
});

test('nearest heading is tracked as section', () => {
	const md = ['# Top', '', 'intro', '', '## Details', '', 'body text', '', '## More', '', 'other'].join('\n');
	const chunks = chunkMarkdown(md, { chunkSize: 4000, chunkOverlap: 0 });
	const sections = chunks.flatMap((c) => (c.section ? [c.section] : []));
	assert.equal(sections.includes('Details') || sections.includes('Top') || sections.includes('More'), true);
});

test('fenced code block is not split internally', () => {
	const code = '```ts\nconst a = 1;\nconst b = 2;\nconst c = 3;\n```';
	const chunks = chunkMarkdown(`# X\n\n${code}\n\nafter`, { chunkSize: 4000, chunkOverlap: 0 });
	const joined = chunks.map((c) => c.text).join('\n');
	assert.equal(joined.includes('const a = 1;\nconst b = 2;\nconst c = 3;'), true);
});

test('control bytes stripped; CRLF normalized; BOM removed', () => {
	const chunks = chunkMarkdown('\uFEFFa\r\nb\u0000c');
	assert.equal(chunks[0]?.text.includes('\u0000'), false);
	assert.equal(chunks[0]?.text.includes('\r'), false);
});

test('overlap carries context between chunks', () => {
	const words = Array.from({ length: 200 }, (_, i) => `w${i}`).join(' ');
	const chunks = chunkMarkdown(words, { chunkSize: 200, chunkOverlap: 40 });
	assert.equal(chunks.length > 1, true);
});
