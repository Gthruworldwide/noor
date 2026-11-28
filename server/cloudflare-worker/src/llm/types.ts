/** Provider-neutral LLM contract. No provider secret ever enters these types. */
export type JsonSchema = Record<string, unknown>;

export type LlmProviderId = 'gemini' | 'workers-ai' | 'anthropic';

export interface LlmToolDefinition {
  name: string;
  description: string;
  input_schema: JsonSchema;
}

export interface LlmToolCall {
  id: string;
  name: string;
  input: Record<string, unknown>;
}

/**
 * Model-facing messages. `native` carries opaque provider parts (for example
 * Gemini thought signatures) so they can be echoed back byte-for-byte.
 */
export type LlmMessage =
  | { role: 'system'; text: string }
  | { role: 'user'; text: string }
  | {
    role: 'assistant';
    text?: string;
    toolCalls?: readonly LlmToolCall[];
    native?: unknown;
  }
  | {
    role: 'tool';
    callId: string;
    name: string;
    result: Record<string, unknown>;
  };

export interface LlmRequest {
  messages: readonly LlmMessage[];
  tools?: readonly LlmToolDefinition[];
  jsonSchema?: JsonSchema;
  maxOutputTokens?: number;
  timeoutMs?: number;
  /** Applied to every provider's output before it is accepted. */
  validate?: (generation: LlmGeneration) => void;
}

export interface LlmGeneration {
  provider: LlmProviderId;
  text: string;
  toolCalls: LlmToolCall[];
  native?: unknown;
}

export interface LlmProvider {
  readonly id: LlmProviderId;
  generate(request: LlmRequest): Promise<LlmGeneration>;
}

/** Minimal structural type for the Cloudflare `AI` binding. */
export interface AiRunner {
  run(model: string, input: Record<string, unknown>): Promise<unknown>;
}
