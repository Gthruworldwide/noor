import { CHUNK_OVERLAP, CHUNK_SIZE } from './config';

/**
 * A retrieval chunk. `text` is the verbatim source slice (nothing is rewritten);
 * `section` is the nearest Markdown heading for citation/context.
 */
export interface Chunk {
	/** Verbatim chunk text from the source document. */
	text: string;
	/** 0-based position of this chunk within the document. */
	index: number;
	/** Nearest preceding Markdown heading, or null. */
	section: string | null;
}

const HEADING_LINE = /^(#{1,6})\s+(.+?)\s*#*\s*$/;
const FENCE = /^\s*(```|~~~)/;
// Sentence boundary incl. Arabic punctuation (؟ ، ۔) and newlines.
const SENTENCE_SPLIT = /(?<=[.!?؟۔…])\s+|\n{2,}/;

function clamp(n: number, min: number, max: number): number {
	return Math.min(max, Math.max(min, n));
}

function normalize(text: string): string {
	return text
		.replace(/^\uFEFF/, '') // strip BOM
		.replace(/\r\n?/g, '\n') // normalize newlines
		.replace(/[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F]/g, '') // drop control bytes
		.replace(/[ \t]+\n/g, '\n') // trailing spaces
		.trim();
}

function isHeadingLine(line: string): boolean {
	return HEADING_LINE.test(line.trim());
}

function headingText(line: string): string {
	const m = line.trim().match(HEADING_LINE);
	return (m?.[2] ?? line.trim()).trim();
}

/** Split markdown into blocks: paragraphs, individual headings, whole code fences. */
function splitBlocks(text: string): string[] {
	const lines = text.split('\n');
	const blocks: string[] = [];
	let buf: string[] = [];
	let inFence = false;

	const flush = () => {
		const joined = buf.join('\n').trim();
		if (joined) blocks.push(joined);
		buf = [];
	};

	for (const line of lines) {
		const fence = FENCE.test(line);
		if (fence) {
			if (!inFence) flush(); // start of code block
			inFence = !inFence;
			buf.push(line);
			if (!inFence) flush(); // end of code block
			continue;
		}
		if (!inFence) {
			if (line.trim() === '') {
				flush();
				continue;
			}
			if (isHeadingLine(line)) {
				flush();
				blocks.push(line.trim()); // heading is its own block
				continue;
			}
		}
		buf.push(line);
	}
	flush();
	return blocks;
}

/** Split one oversized block into pieces ≤ maxLen, sentence-aware with overlap. */
function splitLongBlock(block: string, maxLen: number, overlap: number): string[] {
	if (block.length <= maxLen) return [block];

	const out: string[] = [];
	const pushPiece = (piece: string) => {
		const trimmed = piece.trim();
		if (trimmed) out.push(trimmed);
	};

	const sentences = block.split(SENTENCE_SPLIT).filter((s) => s.trim().length > 0);

	let current = '';
	for (const sentence of sentences) {
		// A single sentence longer than maxLen: hard-cut it with overlap.
		if (sentence.length > maxLen) {
			if (current.trim()) {
				pushPiece(current);
				current = '';
			}
			const step = Math.max(1, maxLen - overlap);
			for (let i = 0; i < sentence.length; i += step) {
				pushPiece(sentence.slice(i, i + maxLen));
			}
			continue;
		}
		const candidate = current ? `${current} ${sentence}` : sentence;
		if (candidate.length > maxLen) {
			pushPiece(current);
			current = sentence;
		} else {
			current = candidate;
		}
	}
	pushPiece(current);
	return out;
}

/** Trim `s` to at most `maxLen` chars, preferring a trailing word boundary. */
function tail(s: string, maxLen: number): string {
	if (maxLen <= 0) return '';
	if (s.length <= maxLen) return s.trim();
	const sliced = s.slice(s.length - maxLen);
	const firstWs = sliced.search(/\s/);
	return (firstWs >= 0 ? sliced.slice(firstWs + 1) : sliced).trim();
}

/**
 * Chunk a Markdown document. Preserves verbatim text; never rewrites content.
 * Chunks respect block boundaries, keep code fences intact where possible,
 * are size-bounded, and carry `overlap` chars of context between chunks.
 */
export function chunkMarkdown(
	input: string,
	options: { chunkSize?: number; chunkOverlap?: number } = {},
): Chunk[] {
	const chunkSize = clamp(options.chunkSize ?? CHUNK_SIZE, 100, 100_000);
	const overlap = clamp(options.chunkOverlap ?? CHUNK_OVERLAP, 0, Math.floor(chunkSize / 2));

	const text = normalize(input);
	if (!text) return [];

	const rawBlocks = splitBlocks(text);

	// Track section + expand oversized blocks into size-bounded units.
	const units: Array<{ text: string; section: string | null }> = [];
	let section: string | null = null;
	for (const block of rawBlocks) {
		if (isHeadingLine(block)) {
			section = headingText(block);
			// Keep the heading itself in the stream so it lands in a chunk.
			units.push({ text: block, section });
			continue;
		}
		for (const piece of splitLongBlock(block, chunkSize, overlap)) {
			units.push({ text: piece, section });
		}
	}

	const chunks: Chunk[] = [];
	let current = '';
	let currentSection: string | null = null;
	let carry = '';

	const flush = () => {
		const body = current.trim();
		if (body) {
			chunks.push({ text: body, index: chunks.length, section: currentSection });
			carry = tail(body, overlap);
		}
		current = '';
		currentSection = null;
	};

	/** Leading overlap text for a fresh chunk, trimmed so it always fits. */
	const leadFor = (pieceLen: number): string => {
		if (!carry) return '';
		const room = Math.max(0, chunkSize - pieceLen - 2);
		const lead = tail(carry, room);
		return lead ? `${lead}\n\n` : '';
	};

	for (const unit of units) {
		const pieces =
			unit.text.length > chunkSize ? splitLongBlock(unit.text, chunkSize, overlap) : [unit.text];

		for (const piece of pieces) {
			if (!current) {
				current = `${leadFor(piece.length)}${piece}`;
				currentSection = unit.section;
			} else if (`${current}\n\n${piece}`.length <= chunkSize) {
				current = `${current}\n\n${piece}`;
			} else {
				flush();
				current = `${leadFor(piece.length)}${piece}`;
				currentSection = unit.section;
			}
		}
	}
	flush();

	// Re-number sequentially (flush() pushes in order; defensive).
	return chunks.map((c, i) => ({ ...c, index: i }));
}

/** Build the text actually sent to the embedding model for a chunk. */
export function embeddingText(
	chunk: Chunk,
	meta: { source: string; title?: string | null },
): string {
	const header = [meta.source, meta.title, chunk.section]
		.filter((x): x is string => Boolean(x && x.trim()))
		.join(' — ');
	return header ? `${header}\n\n${chunk.text}` : chunk.text;
}
