export interface Env {
  GEMINI_API_KEY: string;
  ALLOWED_ORIGINS?: string;
  /** Optional Cloudflare Rate Limiting binding; enforced only when configured. */
  RATE_LIMITER?: RateLimit;
}

/** Model pinned by this proxy. Change it deliberately together with tests/docs. */
export const GEMINI_MODEL = 'gemini-2.5-flash';

/** Build the stateless generateContent endpoint without putting the key in the URL. */
export const geminiGenerateUrl = (model: string): string =>
  `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent`;

/** Rendered by the app under every calculation row; never by the model. */
export const ASTRO_DISCLAIMER = 'معلومات فلكية تعليمية، وليست تنبؤًا';
