# Noor AI endpoint and failure contract

This contract keeps configuration errors separate from runtime outages. The Flutter app never interprets an arbitrary HTTP `503` as a missing local endpoint.

## Readiness probe

- The configured app endpoint is normally `https://<worker-host>/ask`.
- Settings can call `GET /health` through `WorkerAiProvider`; the client replaces the final `/ask` path segment with `/health` (or appends `/health` when no `/ask` segment exists).
- `200 {"status":"ready"}` means the Worker is reachable and at least one provider binding/secret is present.
- `503 {"code":"AI_NOT_CONFIGURED","status":"not_configured"}` means the Worker is reachable but has no provider configured.
- The health probe does **not** make an LLM request. It does not verify provider credentials, account quota, rate-limit storage, model availability, or answer quality. It does not spend model tokens.
- The probe is Worker-only. In a `NOOR_AI_PROVIDER=firebase` build it still checks the Worker, because astronomy and the rollback path keep using it; it says nothing about the Firebase path.

## Client-side failures

| Condition | Flutter failure | Meaning |
|---|---|---|
| No configured endpoint value | `MissingEndpointFailure` | No request was sent; set the URL in Settings or at build time. |
| Invalid/non-HTTPS endpoint | `InvalidAiEndpointFailure` | The configured URL is malformed or violates the HTTPS-only policy. |
| Connection/TLS/client transport failure | `SourceUnavailableFailure` | The host could not be reached or the connection could not be established. |
| Request timeout / HTTP 504 | `TimeoutFailure` | The request exceeded its allowed time. |
| HTTP 400 | `MessageFailure` | The request was rejected as malformed. |
| HTTP 413 | `MessageFailure` | The question is longer than the Worker body/question limit. |
| HTTP 404/405 | `AiEndpointNotFoundFailure` | Wrong path, route, or an older Worker that does not implement the health endpoint. |
| HTTP 401/403 | `AiAccessDeniedFailure` | Access policy, authentication, or origin configuration rejected the request. |
| HTTP 429 | `AiRateLimitedFailure` | A per-IP, per-device, global, or tool limit was reached. |
| Unknown HTTP 503 | `AiServiceUnavailableFailure` | Worker/service is unavailable; this is not a local endpoint configuration error. |

## Worker response codes

| HTTP | `code` | Flutter failure | Meaning |
|---|---|---|---|
| 503 | `AI_NOT_CONFIGURED` | `AiNotConfiguredFailure` | No provider binding/secret was configured. The same failure is used when Firebase build values are missing. |
| 503 | `AI_UNAVAILABLE` | `AiUnavailableFailure` | Every configured provider failed, timed out, or returned invalid output. |
| 503 | `AI_RATE_LIMIT_UNAVAILABLE` | `AiRateLimitServiceFailure` | Cloudflare Rate Limiting or abuse-counter storage failed. Requests fail closed. |
| 503 | `AI_REFERENCES_NOT_CONFIGURED` | `AiReferencesNotConfiguredFailure` | Astronomy mode was requested without its reference library. |
| 502 | `AI_GATEWAY_ERROR` | `AiGatewayFailure` | Unexpected upstream/proxy failure; provider response bodies are not exposed. |
| 429 | `AI_RATE_LIMITED` | `AiRateLimitedFailure` | Cloudflare per-IP limiter rejected the request. Other 429 sources map by status too. |

`MissingEndpointFailure` is raised only in `WorkerAiProvider._endpoint()` when neither a saved endpoint nor `NOOR_AI_ENDPOINT` is available. A 503 from a reachable server must never produce it.

## Operational notes

- Deploy the updated Worker before using the Settings health probe. An older Worker may answer `405` to `GET /health` and will be reported as an unsupported/outdated endpoint.
- Keep provider secrets in Cloudflare Worker Secrets only. The health endpoint reveals only a generic ready/not-configured state; it does not reveal provider names or secret values.
- A `ready` health response is a configuration signal, not a guarantee that the next generation succeeds. Actual provider status is learned from the subsequent `/ask` response.
- The app records only the failure type, HTTP status, and host in local diagnostics; it must not log prompts, API keys, provider response bodies, or device identifiers.
