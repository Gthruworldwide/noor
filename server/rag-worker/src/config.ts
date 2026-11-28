/**
 * Pinned models and limits. Change deliberately, with tests and docs.
 *
 * Embedding + generation models are NOT user-adjustable per request and are
 * NOT taken from any document. `docs/CONTENT_RULES.md` and repo rules require
 * that AI is never a source of religious text; here the model only rephrases
 * retrieved project documentation with citations.
 */

/** Multilingual embedding model (Arabic + English + 100 languages). 1024 dims. */
export const EMBEDDING_MODEL = '@cf/baai/bge-m3';
/** Output dimensions of {@link EMBEDDING_MODEL}. Must match Vectorize index dims. */
export const EMBEDDING_DIMENSIONS = 1024;

/** Text generation model. Verified on the Workers AI catalog. */
export const GENERATION_MODEL = '@cf/meta/llama-3.3-70b-instruct-fp8-fast';
/** Context window is 24k tokens; keep retrieved context small. */
export const MAX_GENERATION_TOKENS = 512;
/** Low temperature: factual, grounded answers over the provided context. */
export const GENERATION_TEMPERATURE = 0.2;

/** Retrieval. */
export const DEFAULT_TOP_K = 5;
export const MAX_TOP_K = 20;

/** Chunking (characters, Unicode code units). */
export const CHUNK_SIZE = 1200;
export const CHUNK_OVERLAP = 150;

/** Batching for embedding + upsert. Vectorize Workers upsert max is 1000. */
export const EMBED_BATCH_SIZE = 32;
export const UPSERT_BATCH_SIZE = 500;

/** Input validation. */
export const MIN_QUESTION_CHARS = 1;
export const DEFAULT_MAX_QUESTION_CHARS = 1500;
export const MAX_SOURCE_CHARS = 512;
export const MAX_TITLE_CHARS = 200;
export const MAX_DOCUMENT_CHARS = 1_000_000; // per document
export const MAX_DOCUMENTS_PER_REQUEST = 100;
export const MAX_ASK_BODY_BYTES = 16_000;
export const MAX_INGEST_BODY_BYTES = 4_000_000;
export const MAX_DELETE_IDS = 1000;

/** Control bytes (not \\t \\n \\r) are rejected; prevents log/parser smuggling. */
export const CONTROL_CHARS = /[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F]/;

/** Prefix for vector IDs; filtered out of answers defensively. */
export const ID_NAMESPACE = 'doc';
