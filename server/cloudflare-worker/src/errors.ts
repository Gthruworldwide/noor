/** Shared transport-level failures so every mode maps to the same HTTP status. */

/** The upstream provider did not answer before the proxy deadline. */
export class UpstreamTimeoutError extends Error {}

/** The upstream provider answered 429 (quota or per-minute limit). */
export class ProviderBusyError extends Error {}

/** A provider returned text that failed the shared Worker-side contract. */
export class InvalidModelOutputError extends Error {}

/** Every configured provider failed; callers must show the fixed unavailable message. */
export class LlmUnavailableError extends Error {
  readonly code = 'AI_UNAVAILABLE';
}
