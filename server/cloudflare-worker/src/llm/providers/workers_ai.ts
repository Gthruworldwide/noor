import { ProviderBusyError, UpstreamTimeoutError } from '../../errors';
import type {
  AiRunner,
  LlmGeneration,
  LlmMessage,
  LlmProvider,
  LlmRequest,
  LlmToolCall,
} from '../types';

interface WorkersAiResponse {
  response?: unknown;
  tool_calls?: unknown;
  [key: string]: unknown;
}

export interface WorkersAiProviderOptions {
  ai: AiRunner;
  model: string;
  defaultTimeoutMs?: number;
}

const isRecord = (value: unknown): value is Record<string, unknown> =>
  typeof value === 'object' && value !== null && !Array.isArray(value);

/** Workers AI binding adapter. Structured output is re-validated by the Worker. */
export class WorkersAiProvider implements LlmProvider {
  readonly id = 'workers-ai' as const;
  private readonly timeoutMs: number;

  constructor(private readonly options: WorkersAiProviderOptions) {
    this.timeoutMs = options.defaultTimeoutMs ?? 20_000;
  }

  private messages(messages: readonly LlmMessage[]): Array<Record<string, unknown>> {
    const result: Array<Record<string, unknown>> = [];
    for (const message of messages) {
      if (message.role === 'tool') {
        // Traditional function calling returns tool_calls; tool results are sent
        // back as a plain user turn so no provider-specific state is needed.
        result.push({
          role: 'user',
          content: JSON.stringify({ tool_result: message.result, tool: message.name, id: message.callId }),
        });
      } else if (message.role === 'assistant') {
        result.push({
          role: 'assistant',
          content: message.text || JSON.stringify({ tool_calls: message.toolCalls ?? [] }),
        });
      } else {
        result.push({ role: message.role, content: message.text });
      }
    }
    return result;
  }

  private toolCalls(value: unknown): LlmToolCall[] {
    if (!Array.isArray(value)) return [];
    const calls: LlmToolCall[] = [];
    for (const item of value.slice(0, 32)) {
      if (!isRecord(item) || typeof item.name !== 'string') continue;
      calls.push({
        id: typeof item.id === 'string' && item.id.length > 0
          ? item.id
          : `workers-ai-${calls.length + 1}`,
        name: item.name,
        input: isRecord(item.arguments) ? item.arguments : {},
      });
    }
    return calls;
  }

  private text(value: unknown): string {
    if (typeof value === 'string') return value.trim();
    if (value === undefined || value === null) return '';
    return JSON.stringify(value);
  }

  async generate(request: LlmRequest): Promise<LlmGeneration> {
    const timeoutMs = request.timeoutMs ?? this.timeoutMs;
    const input: Record<string, unknown> = {
      messages: this.messages(request.messages),
      ...(request.tools
        ? {
          tools: request.tools.map((tool) => ({
            name: tool.name,
            description: tool.description,
            parameters: tool.input_schema,
          })),
        }
        : {}),
      // GLM-4.7-Flash does not advertise JSON Mode. Structured output is
      // enforced by REFS_SYSTEM_PROMPT plus Worker-side schema validation.
    };

    let timer: ReturnType<typeof setTimeout> | undefined;
    let response: unknown;
    try {
      response = await Promise.race([
        this.options.ai.run(this.options.model, input),
        new Promise<never>((_resolve, reject) => {
          timer = setTimeout(
            () => reject(new UpstreamTimeoutError()),
            timeoutMs,
          );
        }),
      ]);
    } catch (error) {
      const status = isRecord(error) ? error.status : undefined;
      const message = error instanceof Error ? error.message.toLowerCase() : '';
      if (status === 429 || message.includes('rate limit') || message.includes('quota')) {
        throw new ProviderBusyError();
      }
      throw error;
    } finally {
      if (timer !== undefined) clearTimeout(timer);
    }

    if (!isRecord(response)) throw new Error('Workers AI returned no object');
    const data = response as WorkersAiResponse;
    return {
      provider: this.id,
      text: this.text(data.response),
      toolCalls: this.toolCalls(data.tool_calls),
    };
  }
}
