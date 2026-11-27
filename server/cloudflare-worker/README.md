# Optional AI proxy (Cloudflare Worker)

This proxy keeps the Anthropic API key on the server. Never copy the key into Flutter source, a `.env` bundled with the app, or an OpenCode prompt.

Two modes are served from the same `/ask` endpoint:

| Request body | Response |
|---|---|
| `{"question":"..."}` | `{answer, disclaimer}` — general Islamic information, no fatwa |
| `{"question":"...","mode":"refs"}` | `{refs:[...]}` — candidates verified locally by the app |
| `{"question":"...","mode":"astronomy"}` | `{mode, results, explanation, toolCallCount, disclaimer}` — calculation-first astronomy |

The astronomy mode runs an Anthropic tool-use loop with a 15-tool whitelist, a maximum of eight calls and a 25-second deadline. Every number in `results.raw` is produced by `astronomy-engine@2.1.19` (MIT) inside the Worker; the model never supplies a numeric value. Curated term/equation notes in `docs/astro_reference/*.md` are bundled as text and read through `lookup_reference`. The app shows the raw table and strips explanation sentences containing numbers or dates that are not present in that table.

## Local checks

```bash
npm install
npm test
npm run typecheck
npx wrangler deploy --dry-run --outdir dist
```

The dev-only fixture generator is documented in `docs/ASTRONOMY.md` after the cross-check fixtures are added.

## Deploy (not performed by the coding agent)

1. Install Node.js and Wrangler using the current Cloudflare instructions.
2. From this directory, run `npx wrangler login`.
3. Verify `ANTHROPIC_MODEL` in `wrangler.toml` against a model ID currently supported by your Anthropic account. Do not rely on a name copied from an old prompt.
4. Set the secret: `npx wrangler secret put ANTHROPIC_API_KEY`.
5. Set `ALLOWED_ORIGINS` only if you have browser clients with known production origins. Mobile requests commonly omit Origin; CORS is not authentication.
6. Run `npx wrangler deploy` and copy the resulting Worker URL.
7. Build Flutter with: `flutter run --dart-define=NOOR_AI_ENDPOINT=https://YOUR-WORKER.workers.dev/ask`.

## Before public release

- Enable Cloudflare rate limiting / WAF rules and budget alerts (the Worker enforces input size, an eight-call cap and a deadline, but this is not a complete abuse-prevention system).
- Restrict request sizes and add abuse controls at the edge.
- Review privacy disclosures and provider terms.
- Do not log request bodies or the question text.
- Test invalid JSON, oversized questions, invalid Origin, provider timeout, provider quota errors, unknown tools, out-of-range dates and tool-limit responses.
