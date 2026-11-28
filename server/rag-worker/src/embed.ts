import { EMBED_BATCH_SIZE, EMBEDDING_DIMENSIONS, EMBEDDING_MODEL } from './config';

/** Narrow an unknown Workers AI result into embedding vectors; never trust shape blindly. */
export function extractEmbeddings(result: unknown, expected: number): number[][] {
	const data = (result as { data?: unknown } | null)?.data;
	if (!Array.isArray(data)) throw new Error('Workers AI embeddings: missing `data` array');

	// Single flat vector for a single input -> wrap.
	if (data.length > 0 && typeof data[0] === 'number') {
		const vec = (data as unknown[]).map(Number);
		validateVector(vec, expected);
		return [vec];
	}

	const vectors = data.map((row) => {
		if (!Array.isArray(row)) throw new Error('Workers AI embeddings: row is not an array');
		const vec = row.map(Number);
		validateVector(vec, expected);
		return vec;
	});
	return vectors;
}

function validateVector(vec: number[], expected: number): void {
	if (vec.length !== expected) {
		throw new Error(`Embedding dimension mismatch: got ${vec.length}, expected ${expected}`);
	}
	for (const v of vec) {
		if (!Number.isFinite(v)) throw new Error('Embedding contains non-finite value');
	}
}

/** Embed many texts with {@link EMBEDDING_MODEL}, batching and preserving order. */
export async function embedTexts(ai: Ai, texts: string[]): Promise<number[][]> {
	const out: number[][] = [];
	for (let i = 0; i < texts.length; i += EMBED_BATCH_SIZE) {
		const batch = texts.slice(i, i + EMBED_BATCH_SIZE);
		const result = await ai.run(EMBEDDING_MODEL, { text: batch, truncate_inputs: true });
		const vectors = extractEmbeddings(result, EMBEDDING_DIMENSIONS);
		if (vectors.length !== batch.length) {
			throw new Error(`Embedding count mismatch: got ${vectors.length}, expected ${batch.length}`);
		}
		out.push(...vectors);
	}
	return out;
}

/** Embed a single query string. */
export async function embedQuery(ai: Ai, text: string): Promise<number[]> {
	const [vector] = await embedTexts(ai, [text]);
	if (!vector) throw new Error('Failed to embed query');
	return vector;
}
