import { CONTROL_CHARS } from './config';

/**
 * Read at most `maxBytes` of a request body. `Content-Length` is advisory; a
 * client can omit it, so the stream itself is bounded and cancelled on overflow.
 * Returns null if the body exceeds `maxBytes`.
 */
export async function readBodyWithLimit(request: Request, maxBytes: number): Promise<string | null> {
	if (!request.body) return '';
	const reader = request.body.getReader();
	const decoder = new TextDecoder();
	let bytes = 0;
	let text = '';
	try {
		for (;;) {
			const { done, value } = await reader.read();
			if (done) break;
			bytes += value.byteLength;
			if (bytes > maxBytes) {
				await reader.cancel().catch(() => undefined);
				return null;
			}
			text += decoder.decode(value, { stream: true });
		}
		text += decoder.decode();
		return text;
	} finally {
		reader.releaseLock();
	}
}

/** Collapse whitespace; reject control bytes; enforce a length window. */
export function normalizeQuestion(raw: string, minChars: number, maxChars: number): string | null {
	if (CONTROL_CHARS.test(raw)) return null;
	const collapsed = raw.replace(/[ \t\r\n]+/g, ' ').trim();
	if (collapsed.length < minChars || collapsed.length > maxChars) return null;
	return collapsed;
}

/** Constant-time string equality to avoid timing oracles on secrets. */
export async function timingSafeEqual(a: string, b: string): Promise<boolean> {
	const enc = new TextEncoder();
	const [ha, hb] = await Promise.all([
		crypto.subtle.digest('SHA-256', enc.encode(a)),
		crypto.subtle.digest('SHA-256', enc.encode(b)),
	]);
	const va = new Uint8Array(ha);
	const vb = new Uint8Array(hb);
	if (va.length !== vb.length) return false;
	let diff = 0;
	for (let i = 0; i < va.length; i++) diff |= (va[i] ?? 0) ^ (vb[i] ?? 0);
	return diff === 0;
}

/** Safe JSON.parse; returns null on any error. */
export function parseJson(raw: string): unknown {
	try {
		return JSON.parse(raw);
	} catch {
		return null;
	}
}

/** Strip control bytes + collapse whitespace from short metadata strings. */
export function cleanMetadataString(raw: unknown, maxChars: number): string | null {
	if (typeof raw !== 'string') return null;
	if (CONTROL_CHARS.test(raw)) return null;
	const cleaned = raw.replace(/[ \t\r\n]+/g, ' ').trim();
	if (!cleaned) return null;
	return cleaned.slice(0, maxChars);
}

/** CORS allow-list; null origin (non-browser) -> '*'; unknown origin -> null. */
export function allowedOrigin(request: Request, allowedOrigins: string | undefined): string | null {
	const origin = request.headers.get('Origin');
	if (!origin) return '*';
	const allowed = (allowedOrigins ?? '')
		.split(',')
		.map((v) => v.trim())
		.filter(Boolean);
	return allowed.includes(origin) ? origin : null;
}

export function corsHeaders(origin: string): Record<string, string> {
	return {
		'Access-Control-Allow-Origin': origin,
		'Access-Control-Allow-Methods': 'POST, OPTIONS',
		'Access-Control-Allow-Headers': 'Content-Type, Authorization',
		'Access-Control-Max-Age': '86400',
		'Cache-Control': 'no-store',
		'X-Content-Type-Options': 'nosniff',
		Vary: 'Origin',
	};
}
