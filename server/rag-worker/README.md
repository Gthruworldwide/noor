# `noor-docs-rag` — RAG over documentation (Vectorize + Workers AI)

A Cloudflare **Worker** that answers questions over **your documentation** using a
classic Retrieval-Augmented Generation (RAG) pipeline:

```
documents ──▶ chunk (Markdown-aware) ──▶ embed ──▶ Vectorize (vector DB)
                                                         ▲
question ──▶ embed ──▶ Vectorize.query (top-K) ──────────┘
                                │
                                ▼
                 Workers AI chat model (grounded, cited answer)
```

Two products, no other infrastructure:

- **[Vectorize](https://developers.cloudflare.com/vectorize/)** — managed vector index for semantic search.
- **[Workers AI](https://developers.cloudflare.com/workers-ai/)** — managed inference; no provider API key, nothing secret in the client.

Runs as a standalone Worker. It does **not** require any changes to the NOR
Flutter app, and it is **not** wired into the app's existing `اسأل` worker
(`server/cloudflare-worker/`). It is a separate, reusable pipeline.

> **Project rules still apply.** Inside this repo, `docs/CONTENT_RULES.md` and
> `AGENTS.md` are non-negotiable: AI is **never** a source of religious text or
> takhrij; no invented verses/hadith/grades/sources; quoted religious text comes
> only from verified local data; answers are informational, not fatwa. This
> worker answers over **project documentation** and is built to abstain +
> cite, but it is not a substitute for those checks.

---

## Pinned models

| Role | Model | Notes |
|---|---|---|
| Embeddings | `@cf/baai/bge-m3` | Multilingual (Arabic + English + 100 langs), **1024 dims**, 60k ctx. Verified on the Workers AI catalog. |
| Generation | `@cf/meta/llama-3.3-70b-instruct-fp8-fast` | 24k ctx; `messages` in, `{ response }` out. Verified on the Workers AI catalog. |

Models are **pinned in `src/config.ts`**; they are not user-adjustable per
request. **Ingestion and query use the same embedding model + preprocessing.**
Changing the embedding model requires a **new index + re-embedding** (dimensions
must match the index). See `src/config.ts`.

> The model catalog changes. Verify current IDs/schemas/pricing against
> <https://developers.cloudflare.com/workers-ai/models/index.md> before relying
> on them. This project was built against Wrangler 4.169.0 + TypeScript.

---

## Prerequisites

- Node.js **22.18+** (this repo runs Node 22).
- A Cloudflare account. Wrangler auth: `npx wrangler login` (or `CLOUDFLARE_API_TOKEN`).
- **Vectorize** access on your plan. See [Vectorize pricing/limits](https://developers.cloudflare.com/vectorize/platform/limits/index.md).

This project uses **Wrangler** (not `cf`) because the repo already uses Wrangler
for `server/cloudflare-worker/`, Wrangler 4.169.0 is installed locally, and
`cf` would need separate auth. Use `npx wrangler …` from this folder.

---

## 1. Create the Vectorize index

Dimensions must match the embedding model (**1024** for `@cf/baai/bge-m3`);
metric **cosine**. These cannot be changed in place — make a new index to change them.

```sh
npx wrangler vectorize create noor-docs --dimensions=1024 --metric=cosine
```

Optional metadata filtering (not required for basic RAG):

```sh
npx wrangler vectorize create-metadata-index noor-docs --property-name=kind --type=string
```

Edit `wrangler.jsonc` so `vectorize[0].index_name` matches (`noor-docs` here).

---

## 2. Install + generate types

```sh
npm install
npm run types          # wrangler types -> worker-configuration.d.ts (gitignored)
```

Re-run `npm run types` after editing `wrangler.jsonc`.

---

## 3. Set the ingestion secret

Mutation endpoints (`POST /ingest`, `POST /delete`) require a bearer token.
**Never** put it in `wrangler.jsonc`, source, Git, or logs.

```sh
npx wrangler secret put INGEST_SECRET      # enter a long random value at the prompt
```

If `INGEST_SECRET` is not set, ingestion is **disabled** (fail closed).
`POST /ask` does not require a secret — it is rate-limited + origin-restricted;
put it behind Cloudflare Access / your own auth for private docs (see Security).

---

## 4. Deploy

```sh
npm run typecheck
npm test
npx wrangler deploy --dry-run     # verify bindings + build
npx wrangler deploy
```

---

## 5. Ingest your documentation

```sh
RAG_ENDPOINT=https://noor-docs-rag.<account>.workers.dev \
RAG_INGEST_SECRET=<the INGEST_SECRET> \
npm run ingest -- --docs ../../docs
```

- `--docs <dir>`: folder scanned recursively for `.md` / `.markdown` / `.mdx` / `.txt`
  (skips `node_modules`, `.git`, `dist`, `build`, `.wrangler`, `.agents`, dot-dirs).
  Default inside this package is `docs`; point it at your documentation root.
- Sends whole documents; the **worker chunks** them (`src/chunk.ts`: ~1200 chars,
  150 overlap, Markdown-aware, verbatim, nearest-heading `section`, fenced code
  kept intact; Arabic-safe; nothing rewritten).
- **Deterministic vector IDs** `doc:<sha256(source)[:40]>:<chunkIndex>`; re-ingesting
  a source **upserts** (overwrites). The script tracks `.rag-manifest.json` to
  delete stale tail chunks when a document shrinks, and to remove sources that
  disappeared. `.rag-manifest.json` is local-only — do not commit it.
- **Vectorize mutations are asynchronous**: a completed upsert returns a
  `mutationId`; vectors are typically searchable within a few seconds. Wait
  before querying.

You can also `POST /ingest` directly (see API).

---

## 6. Ask

```sh
curl -s https://noor-docs-rag.<account>.workers.dev/ask \
  -H 'Content-Type: application/json' \
  -d '{ "question": "How is the app built?", "topK": 5 }'
```

```json
{
  "answer": "Flutter 3.50+ … [1]",
  "sources": [
    { "n": 1, "id": "doc:…:0", "score": 0.83, "source": "README.md", "title": "نور", "section": "ما الذي يوفّره المشروع؟", "chunkIndex": 0, "text": "…" }
  ],
  "retrieved": 1,
  "embeddingModel": "@cf/baai/bge-m3",
  "generationModel": "@cf/meta/llama-3.3-70b-instruct-fp8-fast",
  "grounded": true
}
```

- Answer is **grounded in retrieved context only**; the model is instructed to
  say it doesn't know if the answer isn't in the docs, to **cite `[n]`**, to
  answer in the question's language (Arabic/English…), and to treat context as
  untrusted. Sources are returned verbatim for verification.
- `topK` (optional): 1–20, default 5 (`TOP_K` var).
- `grounded:false` when nothing relevant was retrieved.

---

## HTTP API

| Route | Auth | Body | Returns |
|---|---|---|---|
| `GET /health` | none | — | `{ ok, embeddingModel, generationModel }` |
| `POST /ask` | none (rate-limited, CORS) | `{ question, topK? }` | `RagAnswer` |
| `POST /ingest` | `Authorization: Bearer <INGEST_SECRET>` | `{ documents: [{ id?, source, title?, text, metadata? }] }` (or a bare array) | `{ documents, chunks, upserted, mutationIds, sources[], embeddingModel }` |
| `POST /delete` | `Authorization: Bearer <INGEST_SECRET>` | `{ ids: string[] }` (≤1000) | `{ deleted, mutationId? }` |
| `OPTIONS *` | — | — | CORS preflight |

`metadata` on a document: extra **scalar** fields (string/number/boolean, safe
keys, bounded, control-byte-free) stored on every chunk for filtering/citation.

### Input validation

- `question`: string, trimmed, whitespace-collapsed, **1–1500 chars** (`MAX_QUESTION_CHARS`), **no control bytes**.
- Body size capped (`/ask` 16 KB, `/ingest` 4 MB, `/delete` 16 KB); streaming-bounded.
- Safe JSON; unknown/invalid shapes rejected; `topK` clamped; `documents` ≤ 100;
  per-document `text` ≤ 1M; `source`/`title` bounded + control-byte-free.
- Constant-time secret comparison; **fail-closed** auth; **CORS allow-list**
  (`ALLOWED_ORIGINS`, comma-separated; empty = no cross-origin browser; requests
  without `Origin` are not CORS-blocked; **CORS ≠ authentication**).
- **Per-IP rate limiting** via the `RATE_LIMITER` binding (30 req/60s default;
  tune in `wrangler.jsonc`). Add Cloudflare WAF + budget limits for production.

---

## Security & privacy

- **No secrets in code/config/Git.** `INGEST_SECRET` is a Wrangler secret;
  Workers AI needs no key. Nothing sensitive in `wrangler.jsonc`.
- **No user content in logs.** Structured logs contain event names + non-sensitive
  counts only — never question text, answer, document text, or secrets.
- **No analytics, no tracking, no new permissions.**
- Documents are stored in **your** Vectorize index on Cloudflare; no third-party
  vector DB. Source text kept **verbatim** in chunk metadata for citation;
  nothing is rewritten/normalized for display. (This pipeline does not itself
  apply NOR's Qur'an/hadith rules — see note above; don't index content you
  can't answer over.)
- `observability` (Workers Logs + Traces) is enabled; logs must not contain PII.

See `docs/SECURITY_AND_PRIVACY.md` and `docs/CONTENT_RULES.md` (repo root) for
the NOR baseline this inherits.

---

## Local development

```sh
cp .dev.vars.example .dev.vars      # set INGEST_SECRET=dev-only-change-me
npm run types
npm run dev                          # wrangler dev (port 8787)
```

**Vectorize must run remotely** (`"remote": true` on the binding; plain local
mode errors `Binding VECTORIZE needs to be run remotely`). Workers AI infers
remotely. `wrangler dev` therefore talks to your **real** `noor-docs` index and
real Workers AI; `POST /ingest` will **mutate** it. For experiments, create a
scratch index and point `vectorize[0].index_name` at it. `.dev.vars` provides
`INGEST_SECRET` for the local Worker (never commit it; `wrangler dev --remote`
uses remote secrets instead).

Test `/ingest` then `/ask` against `http://127.0.0.1:8787`, e.g.:

```sh
node scripts/ingest-docs.mjs --docs ../../docs \
  --endpoint http://127.0.0.1:8787 --secret dev-only-change-me
```

---

## Tests

```sh
npm test            # node:test + tsx; chunking, security, embeddings, ingestion parsing
npm run typecheck   # tsc --noEmit
npx wrangler deploy --dry-run
```

Unit tests use no network. Live behavior (real Workers AI + Vectorize) must be
verified against a deployed Worker. See `docs/PROGRESS.md` style honesty:
this README does not claim iOS/device testing or production deployment.

---

## Chunking details

`src/chunk.ts` `chunkMarkdown()`:

- Normalizes BOM/CRLF, strips control bytes (does **not** strip tashkeel/tatweel
  or rewrite Arabic; verbatim text kept for display/citation).
- Splits on blank lines; headings become their own block + `section`; **fenced
  code blocks** kept intact; oversized blocks split sentence-aware with overlap;
  size-bounded chunks; `overlap` carried between chunks; sequential `index`.
- `embeddingText()` prepends `source — title — section` for embedding quality
  while `metadata.text` stores the **verbatim** chunk.

---

## Limits (verify current)

Vectorize (v2): index dims ≤1536; `topK` ≤100 (≤50 with `returnMetadata:'all'`/
values); **upsert batch ≤1000 (Workers)**; metadata **≤10 KiB/vector**; id ≤64
bytes; ~20M vectors/index; **async** mutations. Workers AI: per-model ctx window
+ pricing; `@cf/baai/bge-m3` 60k ctx; llama-3.3-70b-fp8-fast 24k ctx. Sources:
<https://developers.cloudflare.com/vectorize/platform/limits/index.md>,
<https://developers.cloudflare.com/vectorize/reference/client-api/index.md>,
<https://developers.cloudflare.com/workers-ai/models/index.md>,
<https://developers.cloudflare.com/workers-ai/platform/pricing/index.md>,
<https://developers.cloudflare.com/workers-ai/guides/tutorials/build-a-retrieval-augmented-generation-ai/index.md>.

---

## Files

```
wrangler.jsonc        Worker + Vectorize + AI + ratelimit + observability config
src/config.ts         pinned models + limits
src/env.ts            Env (generated Cloudflare.Env + secrets) + intVar
src/chunk.ts          Markdown-aware verbatim chunker + embeddingText
src/embed.ts          Workers AI embeddings (batched, order-preserving, validated)
src/ids.ts            deterministic vector IDs
src/ingest.ts         validate -> chunk -> embed -> upsert (+ per-source counts)
src/rag.ts            embed query -> Vectorize.query -> grounded cited generation
src/security.ts       body cap, control-byte reject, timing-safe compare, CORS, JSON
src/index.ts          router: /health /ask /ingest /delete + CORS + rate limit + auth
scripts/ingest-docs.mjs  Node CLI: read docs dir -> POST /ingest + /delete, manifest
test/*.test.ts        unit tests
```
