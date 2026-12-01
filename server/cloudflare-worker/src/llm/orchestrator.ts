import {
  ANTHROPIC_MODEL,
  GEMINI_MODEL,
  WORKERS_AI_MODEL,
  type Env,
} from '../env';
import { LlmUnavailableError } from '../errors';
import { AnthropicProvider } from './providers/anthropic';
import { GeminiProvider } from './providers/gemini';
import { WorkersAiProvider } from './providers/workers_ai';
import type { LlmGeneration, LlmProvider, LlmRequest } from './types';

export interface ProviderDeps {
  fetchImpl?: typeof fetch;
  defaultTimeoutMs?: number;
}

/** Gemini → Workers AI → Anthropic. Optional providers are simply absent. */
export function createProviders(env: Env, deps: ProviderDeps = {}): LlmProvider[] {
  const providers: LlmProvider[] = [];
  const geminiApiKey = env.GEMINI_API_KEY?.trim();
  if (geminiApiKey) {
    providers.push(new GeminiProvider({
      apiKey: geminiApiKey,
      model: env.GEMINI_MODEL ?? GEMINI_MODEL,
      fetchImpl: deps.fetchImpl,
      defaultTimeoutMs: deps.defaultTimeoutMs,
    }));
  }
  if (env.AI) {
    providers.push(new WorkersAiProvider({
      ai: env.AI,
      model: env.WORKERS_AI_MODEL ?? WORKERS_AI_MODEL,
      defaultTimeoutMs: deps.defaultTimeoutMs,
    }));
  }
  const anthropicApiKey = env.ANTHROPIC_API_KEY?.trim();
  if (anthropicApiKey) {
    providers.push(new AnthropicProvider({
      apiKey: anthropicApiKey,
      model: env.ANTHROPIC_MODEL ?? ANTHROPIC_MODEL,
      fetchImpl: deps.fetchImpl,
      defaultTimeoutMs: deps.defaultTimeoutMs,
    }));
  }
  return providers;
}

export interface LlmOrchestrator {
  readonly providers: readonly LlmProvider[];
  generate(request: LlmRequest): Promise<LlmGeneration>;
}

/**
 * Tries each configured provider in order. Quota aborts, timeouts and invalid
 * output all move to the next provider; the same validation is reapplied to
 * every provider so a weaker fallback cannot relax the content rules.
 */
export function createLlmOrchestrator(providers: readonly LlmProvider[]): LlmOrchestrator {
  return {
    providers,
    async generate(request: LlmRequest): Promise<LlmGeneration> {
      if (providers.length === 0) throw new LlmUnavailableError();
      for (const provider of providers) {
        try {
          const generation = await provider.generate(request);
          request.validate?.(generation);
          return generation;
        } catch {
          // Never forward provider bodies: they may contain diagnostics or user text.
        }
      }
      throw new LlmUnavailableError();
    },
  };
}
