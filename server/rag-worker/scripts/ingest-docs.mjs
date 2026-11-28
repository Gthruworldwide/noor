#!/usr/bin/env node
/**
 * Ingest a folder of documentation (.md/.markdown/.mdx/.txt) into the RAG worker.
 *
 * The WORKER does chunking + embedding + upsert (single source of truth). This
 * script only reads files, sends them to POST /ingest, and tracks a local
 * manifest so re-ingestion UPDATES in place and removes stale chunks.
 *
 * Usage:
 *   RAG_ENDPOINT=https://<worker>.workers.dev \
 *   RAG_INGEST_SECRET=<secret> \
 *   node scripts/ingest-docs.mjs --docs ../../docs
 *
 *   node scripts/ingest-docs.mjs --docs ./docs --endpoint http://127.0.0.1:8787 --secret dev
 *
 * The manifest (.rag-manifest.json) is local state; it is NOT sent anywhere and
 * should not be committed. No secret is written to disk by this script.
 */
import { createHash } from 'node:crypto';
import { promises as fs } from 'node:fs';
import path from 'node:path';

const EXTS = new Set(['.md', '.markdown', '.mdx', '.txt']);
const SKIP_DIRS = new Set(['node_modules', '.git', '.wrangler', 'dist', 'build', '.dart_tool', '.agents']);
const MAX_DOCS_PER_REQUEST = 50;

function parseArgs(argv) {
	const args = { docs: 'docs', endpoint: process.env.RAG_ENDPOINT, secret: process.env.RAG_INGEST_SECRET, manifest: '.rag-manifest.json' };
	for (let i = 0; i < argv.length; i++) {
		const a = argv[i];
		if (a === '--docs') args.docs = argv[++i];
		else if (a === '--endpoint') args.endpoint = argv[++i];
		else if (a === '--secret') args.secret = argv[++i];
		else if (a === '--manifest') args.manifest = argv[++i];
		else if (a === '--help' || a === '-h') {
			console.log('Usage: node scripts/ingest-docs.mjs --docs <dir> --endpoint <url> --secret <token>');
			process.exit(0);
		}
	}
	return args;
}

async function* walk(dir) {
	const entries = await fs.readdir(dir, { withFileTypes: true });
	for (const entry of entries) {
		const full = path.join(dir, entry.name);
		if (entry.isDirectory()) {
			if (SKIP_DIRS.has(entry.name) || entry.name.startsWith('.')) continue;
			yield* walk(full);
		} else if (entry.isFile() && EXTS.has(path.extname(entry.name).toLowerCase())) {
			yield full;
		}
	}
}

function titleFor(text, filename) {
	const m = text.match(/^#{1,6}\s+(.+?)\s*#*\s*$/m);
	if (m?.[1]) return m[1].trim().slice(0, 200);
	return path.basename(filename, path.extname(filename));
}

/** Mirror src/ids.ts vectorIdFor (Node crypto). */
function vectorIdFor(source, chunkIndex) {
	const hash = createHash('sha256').update(source, 'utf8').digest('hex');
	return `doc:${hash.slice(0, 40)}:${chunkIndex}`;
}

async function loadManifest(file) {
	try {
		return JSON.parse(await fs.readFile(file, 'utf8'));
	} catch {
		return {};
	}
}

async function api(endpoint, route, secret, body) {
	const res = await fetch(`${endpoint.replace(/\/+$/, '')}${route}`, {
		method: 'POST',
		headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${secret}` },
		body: JSON.stringify(body),
	});
	const text = await res.text();
	let json;
	try {
		json = JSON.parse(text);
	} catch {
		json = { raw: text };
	}
	if (!res.ok) throw new Error(`${route} -> HTTP ${res.status}: ${text.slice(0, 500)}`);
	return json;
}

async function deleteIds(endpoint, secret, ids) {
	for (let i = 0; i < ids.length; i += 1000) {
		const batch = ids.slice(i, i + 1000);
		if (batch.length) await api(endpoint, '/delete', secret, { ids: batch });
	}
}

async function main() {
	const args = parseArgs(process.argv.slice(2));
	if (!args.endpoint) {
		console.error('Missing --endpoint or RAG_ENDPOINT');
		process.exit(1);
	}
	if (!args.secret) {
		console.error('Missing --secret or RAG_INGEST_SECRET');
		process.exit(1);
	}

	const docsRoot = path.resolve(args.docs);
	const manifestFile = path.resolve(args.manifest);
	const manifest = await loadManifest(manifestFile);
	const nextManifest = {};

	// Collect documents.
	const documents = [];
	for await (const file of walk(docsRoot)) {
		const raw = await fs.readFile(file, 'utf8');
		if (!raw.trim()) continue;
		const source = path.relative(docsRoot, file).split(path.sep).join('/');
		documents.push({ id: source, source, title: titleFor(raw, file), text: raw });
	}
	documents.sort((a, b) => a.source.localeCompare(b.source));

	const currentSources = new Set(documents.map((d) => d.source));
	let totalChunks = 0;
	let totalDocs = 0;

	// Remove sources that disappeared.
	for (const [source, info] of Object.entries(manifest)) {
		if (currentSources.has(source)) continue;
		const ids = Array.from({ length: info.chunks ?? 0 }, (_, i) => vectorIdFor(source, i));
		if (ids.length) await deleteIds(args.endpoint, args.secret, ids);
		console.log(`removed source "${source}" (${ids.length} chunks)`);
	}

	// Ingest in batches; clean stale tail chunks per source first (overwrite + shrink).
	for (let i = 0; i < documents.length; i += MAX_DOCS_PER_REQUEST) {
		const batch = documents.slice(i, i + MAX_DOCS_PER_REQUEST);

		const stale = [];
		for (const doc of batch) {
			const prev = manifest[doc.source]?.chunks ?? 0;
			for (let c = 0; c < prev; c++) stale.push(vectorIdFor(doc.source, c));
		}
		if (stale.length) await deleteIds(args.endpoint, args.secret, stale);

		const result = await api(args.endpoint, '/ingest', args.secret, { documents: batch });

		for (const s of result.sources ?? []) {
			nextManifest[s.id] = { chunks: s.chunks };
		}
		totalDocs += result.documents ?? batch.length;
		totalChunks += result.chunks ?? 0;
		console.log(`ingested ${totalDocs}/${documents.length} docs (+${result.chunks ?? 0} chunks this batch)`);
	}

	await fs.writeFile(manifestFile, JSON.stringify(nextManifest, null, 2) + '\n', 'utf8');

	console.log(`\nDone. documents=${totalDocs} chunks=${totalChunks}`);
	console.log('Vectorize mutations are asynchronous; allow a few seconds before querying.');
}

main().catch((err) => {
	console.error(err instanceof Error ? err.message : String(err));
	process.exit(1);
});
