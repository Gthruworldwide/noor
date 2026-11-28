import { DEFAULT_MAX_QUESTION_CHARS, DEFAULT_TOP_K, EMBEDDING_MODEL, GENERATION_MODEL, MAX_ASK_BODY_BYTES, MAX_DELETE_IDS, MAX_INGEST_BODY_BYTES, MAX_TOP_K, MIN_QUESTION_CHARS } from './config';
import { type Env, intVar } from './env';
import { ingestDocuments, parseIngestDocuments } from './ingest';
import { answerQuestion } from './rag';
import { allowedOrigin, corsHeaders, normalizeQuestion, parseJson, readBodyWithLimit, timingSafeEqual } from './security';

// ---------- helpers ----------

function json(body: unknown, status: number, headers: Record<string, string>): Response {
	return new Response(JSON.stringify(body), {
		status,
		headers: { ...headers, 'Content-Type': 'application/json; charset=utf-8' },
	});
}

/** Structured log without any user content / secrets. */
function log(event: string, fields: Record<string, unknown> = {}): void {
	try {
		console.log(JSON.stringify({ event, ...fields }));
	} catch {
		/* never let logging break a request */
	}
}

function clientIp(request: Request): string {
	return request.headers.get('CF-Connecting-IP') ?? request.headers.get('X-Forwarded-For') ?? 'unknown';
}

async function rateLimitOk(env: Env, key: string): Promise<boolean> {
	if (!env.RATE_LIMITER) return true; // hardening is optional but recommended
	try {
		const outcome = await env.RATE_LIMITER.limit({ key });
		return outcome.success;
	} catch (err) {
		log('rate_limit_error', { message: err instanceof Error ? err.message : String(err) });
		return true; // fail open on limiter error; caps still apply
	}
}

/** Fail-closed bearer auth for mutation endpoints. Never logs the token. */
async function authorizeMutation(request: Request, env: Env): Promise<boolean> {
	const secret = env.INGEST_SECRET;
	if (!secret) return false;
	const header = request.headers.get('Authorization') ?? '';
	const token = header.startsWith('Bearer ') ? header.slice(7).trim() : '';
	if (!token) return false;
	return timingSafeEqual(token, secret);
}

// ---------- route handlers ----------

async function handleAsk(request: Request, env: Env, headers: Record<string, string>): Promise<Response> {
	if (request.method !== 'POST') return json({ error: 'Method not allowed' }, 405, headers);

	const ip = clientIp(request);
	if (!(await rateLimitOk(env, `ask:${ip}`))) return json({ error: 'Rate limit exceeded' }, 429, headers);

	const maxQuestionChars = intVar(env.MAX_QUESTION_CHARS, DEFAULT_MAX_QUESTION_CHARS, MIN_QUESTION_CHARS, 10_000);
	const topK = intVar(env.TOP_K, DEFAULT_TOP_K, 1, MAX_TOP_K);

	const raw = await readBodyWithLimit(request, MAX_ASK_BODY_BYTES);
	if (raw === null) return json({ error: 'Request body too large' }, 413, headers);

	const parsed = parseJson(raw);
	if (!parsed || typeof parsed !== 'object') return json({ error: 'Invalid JSON body' }, 400, headers);

	const body = parsed as { question?: unknown; topK?: unknown };
	if (typeof body.question !== 'string') return json({ error: '`question` must be a string' }, 400, headers);

	const question = normalizeQuestion(body.question, MIN_QUESTION_CHARS, maxQuestionChars);
	if (!question) {
		return json({ error: `\`question\` must be ${MIN_QUESTION_CHARS}-${maxQuestionChars} chars, no control bytes` }, 400, headers);
	}

	let effectiveTopK = topK;
	if (body.topK !== undefined) {
		if (typeof body.topK !== 'number' || !Number.isFinite(body.topK)) {
			return json({ error: '`topK` must be a number' }, 400, headers);
		}
		effectiveTopK = Math.min(MAX_TOP_K, Math.max(1, Math.trunc(body.topK)));
	}

	try {
		const result = await answerQuestion(env.AI, env.VECTORIZE, question, effectiveTopK);
		log('ask_ok', { retrieved: result.retrieved, grounded: result.grounded });
		return json(result, 200, headers);
	} catch (err) {
		log('ask_error', { message: err instanceof Error ? err.message : String(err) });
		return json({ error: 'Failed to answer question' }, 500, headers);
	}
}

async function handleIngest(request: Request, env: Env, headers: Record<string, string>): Promise<Response> {
	if (request.method !== 'POST') return json({ error: 'Method not allowed' }, 405, headers);

	if (!(await authorizeMutation(request, env))) {
		log('ingest_unauthorized', {});
		return json({ error: 'Unauthorized' }, 401, headers);
	}
	const ip = clientIp(request);
	if (!(await rateLimitOk(env, `ingest:${ip}`))) return json({ error: 'Rate limit exceeded' }, 429, headers);

	const raw = await readBodyWithLimit(request, MAX_INGEST_BODY_BYTES);
	if (raw === null) return json({ error: 'Request body too large' }, 413, headers);

	const parsed = parseJson(raw);
	if (parsed === null) return json({ error: 'Invalid JSON body' }, 400, headers);

	let docs;
	try {
		docs = parseIngestDocuments(parsed);
	} catch (err) {
		return json({ error: err instanceof Error ? err.message : 'Invalid documents' }, 400, headers);
	}
	if (docs.length === 0) return json({ error: 'No documents provided' }, 400, headers);

	try {
		const result = await ingestDocuments(env.AI, env.VECTORIZE, docs);
		log('ingest_ok', { documents: result.documents, chunks: result.chunks, upserted: result.upserted });
		return json(result, 200, headers);
	} catch (err) {
		log('ingest_error', { message: err instanceof Error ? err.message : String(err) });
		return json({ error: 'Failed to ingest documents' }, 500, headers);
	}
}

async function handleDelete(request: Request, env: Env, headers: Record<string, string>): Promise<Response> {
	if (request.method !== 'POST') return json({ error: 'Method not allowed' }, 405, headers);
	if (!(await authorizeMutation(request, env))) return json({ error: 'Unauthorized' }, 401, headers);

	const raw = await readBodyWithLimit(request, MAX_ASK_BODY_BYTES);
	if (raw === null) return json({ error: 'Request body too large' }, 413, headers);
	const parsed = parseJson(raw);
	if (!parsed || typeof parsed !== 'object') return json({ error: 'Invalid JSON body' }, 400, headers);

	const ids = (parsed as { ids?: unknown }).ids;
	if (!Array.isArray(ids) || ids.length === 0 || ids.length > MAX_DELETE_IDS || !ids.every((x) => typeof x === 'string')) {
		return json({ error: `\`ids\` must be a non-empty string array (≤${MAX_DELETE_IDS})` }, 400, headers);
	}

	try {
		const result = await env.VECTORIZE.deleteByIds(ids);
		const mutationId = (result as { mutationId?: string } | null)?.mutationId;
		log('delete_ok', { count: ids.length });
		return json({ deleted: ids.length, ...(mutationId ? { mutationId } : {}) }, 200, headers);
	} catch (err) {
		log('delete_error', { message: err instanceof Error ? err.message : String(err) });
		return json({ error: 'Failed to delete vectors' }, 500, headers);
	}
}

// ---------- worker ----------

export default {
	async fetch(request: Request, env: Env, _ctx: ExecutionContext): Promise<Response> {
		const url = new URL(request.url);
		const route = url.pathname.replace(/\/+$/, '') || '/';

		// CORS allow-list. Requests without an Origin (native/server) are not CORS-blocked.
		const origin = allowedOrigin(request, env.ALLOWED_ORIGINS);
		const hasOrigin = Boolean(request.headers.get('Origin'));
		const baseHeaders = corsHeaders(origin ?? 'null');

		if (request.method === 'OPTIONS') {
			if (hasOrigin && !origin) return json({ error: 'Origin not allowed' }, 403, corsHeaders('null'));
			return new Response(null, { status: 204, headers: baseHeaders });
		}

		if (hasOrigin && !origin) return json({ error: 'Origin not allowed' }, 403, corsHeaders('null'));

		switch (route) {
			case '/health':
				return json(
					{ ok: true, embeddingModel: EMBEDDING_MODEL, generationModel: GENERATION_MODEL },
					200,
					baseHeaders,
				);
			case '/ask':
				return handleAsk(request, env, baseHeaders);
			case '/ingest':
				return handleIngest(request, env, baseHeaders);
			case '/delete':
				return handleDelete(request, env, baseHeaders);
			default:
				return json({ error: 'Not found' }, 404, baseHeaders);
		}
	},
} satisfies ExportedHandler<Env>;
