import { ProviderBusyError, UpstreamTimeoutError } from '../../errors';
import type {
  LlmGeneration,
  LlmMessage,
  LlmProvider,
  LlmRequest,
  LlmToolCall,
} from '../types';

const ENDPOINT = 'https://api.anthropic.com/v1/messages';
const API_VERSION = '2026-10-21';

interface AnthropicResponse {
  content?: Array<{ type?: unknown; text?: unknown; id?: unknown; name?: unknown; input?: unknown }>;
}

export interface AnthropicProviderOptions {
  apiKey: string;
  model: string;
  fetchImpl?: typeof fetch;
  defaultTimeoutMs?: number;
}

const isRecord = (value: unknown): value is Record<string, unknown> =>
  typeof value === 'object' && value !== null && !Array.isArray(value);

/** Optional third provider; constructed only when the secret is present. */
export class AnthropicProvider implements LlmProvider {
  readonly id = 'anthropic' as const;
  private readonly fetchImpl: typeof fetch;
  private readonly timeoutMs: number;

  constructor(private readonly options: AnthropicProviderOptions) {
    this.fetchImpl = options.fetchImpl ?? fetch;
    this.timeoutMs = options.defaultTimeoutMs ?? 20_000;
  }

  private messages(messages: readonly LlmMessage[]): Array<Record<string, unknown>> {
    const result: Array<Record<string, unknown>> = [];
    for (const message of messages) {
      if (message.role === 'system') continue;
      if (message.role === 'user') {
        result.push({ role: 'user', content: message.text });
      } else if (message.role === 'assistant') {
        const content: Array<Record<string, unknown>> = [];
        if (message.text) content.push({ type: 'text', text: message.text });
        for (const call of message.toolCalls ?? []) {
          content.push({ type: 'tool_use', id: call.id, name: call.name, input: call.input });
        }
        if (content.length > 0) result.push({ role: 'assistant', content });
      } else {
        result.push({
          role: 'user',
          content: [{
            type: 'tool_result',
            tool_use_id: message.callId,
            content: JSON.stringify(message.result),
          }],
        });
      }
    }
    return result;
  }

  async generate(request: LlmRequest): Promise<LlmGeneration> {
    const system = messagesSystem(request.messages);
    const controller = new AbortController();
    const timeoutMs = request.timeoutMs ?? this.timeoutMs;
    const timer = setTimeout(() => controller.abort(), timeoutMs);
    let response: Response;
    try {
      response = await this.fetchImpl(ENDPOINT, {
        method: 'POST',
        signal: controller.signal,
        headers: {
          'content-type': 'application/json',
          'x-api-key': this.options.apiKey,
          'anthropic-version': API_VERSION,
        },
        body: JSON.stringify({
          model: this.options.model,
          max_tokens: request.maxOutputTokens ?? 1600,
          ...(system ? { system } : {}),
          messages: this.messages(request.messages),
          ...(request.tools
            ? {
              tools: request.tools.map((tool) => ({
                name: tool.name,
                description: tool.description,
                input_schema: tool.input_schema,
              })),
            }
            : {}),
        }),
      });
    } catch (error) {
      if (controller.signal.aborted) throw new UpstreamTimeoutError();
      throw error;
    } finally {
      clearTimeout(timer);
    }

    if (response.status === 429) throw new ProviderBusyError();
    if (!response.ok) throw new Error(`Anthropic request failed with ${response.status}`);
    const data = await response.json() as AnthropicResponse;
    const blocks = Array.isArray(data.content) ? data.content : [];
    const text = blocks
      .filter((block): block is { type: string; text: string } =>
        block.type === 'text' && typeof block.text === 'string')
      .map((block) => block.text)
      .join('\n')
      .trim();
    const toolCalls: LlmToolCall[] = [];
    for (const block of blocks) {
      if (block.type !== 'tool_use' || typeof block.name !== 'string') continue;
      toolCalls.push({
        id: typeof block.id === 'string' && block.id.length > 0
          ? block.id
          : `anthropic-${toolCalls.length + 1}`,
        name: block.name,
        input: isRecord(block.input) ? block.input : {},
      });
    }
    return { provider: this.id, text, toolCalls };
  }
}

function messagesSystem(messages: readonly LlmMessage[]): string {
  return messages
    .filter((message): message is Extract<LlmMessage, { role: 'system' }> => message.role === 'system')
    .map((message) => message.text)
    .join('\n\n');
}
