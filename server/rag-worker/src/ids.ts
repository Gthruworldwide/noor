import { ID_NAMESPACE } from './config';

/** URL-safe lowercase SHA-256 hex. */
async function sha256Hex(input: string): Promise<string> {
	const data = new TextEncoder().encode(input);
	const digest = await crypto.subtle.digest('SHA-256', data);
	return [...new Uint8Array(digest)].map((b) => b.toString(16).padStart(2, '0')).join('');
}

/**
 * Deterministic vector ID: stable across re-ingestion so re-ingesting a source
 * upserts (overwrites) rather than duplicating. `doc:<40 hex>:<index>` ≤ 64 bytes
 * (Vectorize vector-ID limit), even for large chunk counts.
 */
export async function vectorIdFor(source: string, chunkIndex: number): Promise<string> {
	const hash = await sha256Hex(source);
	return `${ID_NAMESPACE}:${hash.slice(0, 40)}:${chunkIndex}`;
}

/** Short stable hash for a source string (for citations/dedup, not security). */
export async function sourceKey(source: string): Promise<string> {
	const hash = await sha256Hex(source);
	return hash.slice(0, 16);
}
