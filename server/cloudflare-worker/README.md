# Optional AI proxy (Cloudflare Worker)

This proxy keeps the Anthropic API key on the server. Never copy the key into Flutter source, a `.env` bundled with the app, or an OpenCode prompt.

## Deploy

1. Install Node.js and Wrangler using the current Cloudflare instructions.
2. From this directory, run `npx wrangler login`.
3. In Cloudflare, configure `ANTHROPIC_MODEL` to a model ID currently supported by your Anthropic account. Do not rely on a model name copied from an old prompt.
4. Set the secret: `npx wrangler secret put ANTHROPIC_API_KEY`.
5. Set `ALLOWED_ORIGINS` only if you have browser clients with known production origins. Mobile requests commonly omit Origin; CORS is not authentication.
6. Run `npx wrangler deploy` and copy the resulting Worker URL.
7. Build Flutter with: `flutter run --dart-define=NOOR_AI_ENDPOINT=https://YOUR-WORKER.workers.dev/ask`.
   The same endpoint serves two modes: `{question}` for general information and `{question, mode: "refs"}` for local-reference suggestions. Only well-formed references pass the Worker filter, and the app verifies them again against SQLite before display.

## Before public release

- Enable Cloudflare rate limiting / WAF rules and budget alerts.
- Restrict request sizes and add abuse controls.
- Review privacy disclosures and provider terms.
- Do not log request bodies or the question text.
- Test invalid JSON, oversized questions, invalid Origin, provider timeout, and provider quota errors.
- The current Worker is a starter proxy, not a complete production abuse-prevention system.
