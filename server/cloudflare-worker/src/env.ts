export interface Env {
  ANTHROPIC_API_KEY: string;
  ANTHROPIC_MODEL: string;
  ALLOWED_ORIGINS?: string;
}

/** Rendered by the app under every calculation row; never by the model. */
export const ASTRO_DISCLAIMER = 'معلومات فلكية تعليمية، وليست تنبؤًا';
