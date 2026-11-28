import { chunkMarkdown, embeddingText, type Chunk } from './chunk';
import {
	CHUNK_OVERLAP,
	CHUNK_SIZE,
	CONTROL_CHARS,
	EMBEDDING_MODEL,
	MAX_DOCUMENT_CHARS,
	MAX_SOURCE_CHARS,
	MAX_TITLE_CHARS,
	UPSERT_BATCH_SIZE,
} from './config';
import { embedTexts } from './embed';
import { vectorIdFor } from './ids';
import { cleanMetadataString } from './security';

/** A document submitted for ingestion. */
export interface IngestDocument {
	/** Stable identifier for the document; defaults to `source`. Used for vector IDs. */
	id?: string;
	/** Human-readable origin (path, URL, key). Stored for citation. */
	source: string;
	/** Optional title. */
	title?: string;
	/** Full raw text (Markdown/plain). Not rewritten; only chunked. */
	text: string;
	/** Optional extra scalar metadata (string/number/boolean). Bounded; control bytes rejected. */
	metadata?: Record<string, string | number | boolean>;
}

export interface IngestResult {
	documents: number;
	chunks: number;
	upserted: number;
	/** Vectorize async mutation IDs returned per upsert batch. */
	mutationIds: string[];
	embeddingModel: string;
	/** Per-document chunk counts (id = `id ?? source`; `idBase` key used for vector IDs). */
	sources: Array<{ id: string; source: string; chunks: number }>;
}

interface PreparedVector {
	id: string;
	values: number[];
	metadata: Record<string, VectorizeVectorMetadataValue>;
}

const MAX_METADATA_KEYS = 16;
const MAX_METADATA_VALUE_CHARS = 256;

function sanitizeExtraMetadata(raw: unknown): Record<string, string | number | boolean> {
	const out: Record<string, string | number | boolean> = {};
	if (!raw || typeof raw !== 'object') return out;
	const entries = Object.entries(raw as Record<string, unknown>).slice(0, MAX_METADATA_KEYS);
	for (const [key, value] of entries) {
		if (!/^[A-Za-z0-9_.-]{1,64}$/.test(key)) continue;
		if (typeof value === 'string') {
			if (CONTROL_CHARS.test(value)) continue;
			out[key] = value.slice(0, MAX_METADATA_VALUE_CHARS);
		} else if (typeof value === 'number' && Number.isFinite(value)) {
			out[key] = value;
		} else if (typeof value === 'boolean') {
			out[key] = value;
		}
	}
	return out;
}

/** Validate + normalize an unknown request body into `IngestDocument[]`. */
export function parseIngestDocuments(raw: unknown): IngestDocument[] {
	const list = Array.isArray(raw)
		? raw
		: raw && typeof raw === 'object' && Array.isArray((raw as { documents?: unknown }).documents)
			? ((raw as { documents: unknown[] }).documents)
			: null;
	if (!list) throw new Error('Body must be `{ "documents": [...] }` or an array');

	const docs: IngestDocument[] = [];
	for (const item of list) {
		if (!item || typeof item !== 'object') throw new Error('Each document must be an object');
		const obj = item as Record<string, unknown>;
		const source = cleanMetadataString(obj.source, MAX_SOURCE_CHARS);
		if (!source) throw new Error('Each document requires a non-empty `source`');
		if (typeof obj.text !== 'string') throw new Error(`Document "${source}": \`text\` must be a string`);
		if (obj.text.length > MAX_DOCUMENT_CHARS) {
			throw new Error(`Document "${source}": \`text\` exceeds ${MAX_DOCUMENT_CHARS} chars`);
		}
		const id = cleanMetadataString(obj.id, MAX_SOURCE_CHARS) ?? source;
		const title = cleanMetadataString(obj.title, MAX_TITLE_CHARS);
		docs.push({
			id,
			source,
			...(title ? { title } : {}),
			text: obj.text,
			metadata: sanitizeExtraMetadata(obj.metadata),
		});
	}
	return docs;
}

/**
 * Chunk documents, embed chunks with the SAME model used at query time, and
 * upsert into Vectorize in batches. Deterministic IDs => re-ingestion upserts.
 */
export async function ingestDocuments(ai: Ai, vectorize: VectorizeIndex, docs: IngestDocument[]): Promise<IngestResult> {
	// 1) Chunk everything; remember provenance per chunk.
	const prepared: Array<Omit<PreparedVector, 'values'>> = [];
	const embedInputs: string[] = [];
	const perSource: Array<{ id: string; source: string; chunks: number }> = [];

	for (const doc of docs) {
		const source = doc.source;
		const idBase = doc.id ?? source;
		const title = doc.title ?? null;
		const chunks: Chunk[] = chunkMarkdown(doc.text, { chunkSize: CHUNK_SIZE, chunkOverlap: CHUNK_OVERLAP });
		perSource.push({ id: idBase, source, chunks: chunks.length });

		for (const chunk of chunks) {
			const id = await vectorIdFor(idBase, chunk.index);
			// Keep verbatim text in metadata so answers can cite + quote without a second store.
			const metadata: Record<string, VectorizeVectorMetadataValue> = {
				kind: 'chunk',
				source,
				docId: idBase,
				chunkIndex: chunk.index,
				text: chunk.text,
				...(title ? { title } : {}),
				...(chunk.section ? { section: chunk.section } : {}),
				...(doc.metadata ?? {}),
			};
			prepared.push({ id, metadata });
			embedInputs.push(embeddingText(chunk, { source, title }));
		}
	}

	if (prepared.length === 0) {
		return { documents: docs.length, chunks: 0, upserted: 0, mutationIds: [], embeddingModel: EMBEDDING_MODEL, sources: perSource };
	}

	// 2) Embed in order (batched inside embedTexts). Same model + preprocessing as queries.
	const vectors = await embedTexts(ai, embedInputs);

	const toUpsert: PreparedVector[] = prepared.map((p, i) => ({ ...p, values: vectors[i] ?? [] }));

	// 3) Upsert in batches ≤ Vectorize limit.
	const mutationIds: string[] = [];
	let upserted = 0;
	for (let i = 0; i < toUpsert.length; i += UPSERT_BATCH_SIZE) {
		const batch = toUpsert.slice(i, i + UPSERT_BATCH_SIZE);
		const result = await vectorize.upsert(
			batch.map((v) => ({ id: v.id, values: v.values, metadata: v.metadata })),
		);
		upserted += batch.length;
		const mutationId = (result as { mutationId?: string; idsCount?: number } | null)?.mutationId;
		if (typeof mutationId === 'string') mutationIds.push(mutationId);
	}

	return {
		documents: docs.length,
		chunks: prepared.length,
		upserted,
		mutationIds,
		embeddingModel: EMBEDDING_MODEL,
		sources: perSource,
	};
}
