import { ProviderBusyError, UpstreamTimeoutError } from '../../errors';
import { geminiSchema } from '../schema';
import type {
  JsonSchema,
  LlmGeneration,
  LlmMessage,
  LlmProvider,
  LlmRequest,
  LlmToolCall,
} from '../types';

interface GeminiPart {
  text?: unknown;
  thought?: unknown;
  functionCall?: { name?: unknown; args?: unknown; id?: unknown };
  [key: string]: unknown;
}

interface GeminiResponse {
  candidates?: Array<{ content?: { parts?: GeminiPart[] } }>;
}

export interface GeminiProviderOptions {
  apiKey: string;
  model: string;
  fetchImpl?: typeof fetch;
  defaultTimeoutMs?: number;
}

/** Official Gemini REST `generateContent` adapter (x-goog-api-key stays server-side). */
export class GeminiProvider implements LlmProvider {
  readonly id = 'gemini' as const;
  private readonly fetchImpl: typeof fetch;
  private readonly timeoutMs: number;

  constructor(private readonly options: GeminiProviderOptions) {
    this.fetchImpl = options.fetchImpl ?? fetch;
    this.timeoutMs = options.defaultTimeoutMs ?? 20_000;
  }

  private url(): string {
    return `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(this.options.model)}:generateContent`;
  }

  private contents(messages: readonly LlmMessage[]): Array<Record<string, unknown>> {
    const contents: Array<Record<string, unknown>> = [];
    for (const message of messages) {
      if (message.role === 'system') continue;
      if (message.role === 'user') {
        contents.push({ role: 'user', parts: [{ text: message.text }] });
      } else if (message.role === 'assistant') {
        const parts = Array.isArray(message.native)
          ? message.native as GeminiPart[]
          : [
            ...(message.text ? [{ text: message.text }] : []),
            ...(message.toolCalls ?? []).map((call) => ({
              functionCall: { id: call.id, name: call.name, args: call.input },
            })),
          ];
        if (parts.length > 0) contents.push({ role: 'model', parts });
      } else {
        contents.push({
          role: 'function',
          parts: [{
            functionResponse: {
              id: message.callId,
              name: message.name,
              response: message.result,
            },
          }],
        });
      }
    }
    return contents;
  }

  private system(messages: readonly LlmMessage[]): string {
    return messages
      .filter((message): message is Extract<LlmMessage, { role: 'system' }> => message.role === 'system')
      .map((message) => message.text)
      .join('\n\n');
  }

  private generationConfig(jsonSchema: JsonSchema | undefined, maxOutputTokens: number): Record<string, unknown> {
    return {
      maxOutputTokens,
      ...(jsonSchema
        ? {
          responseMimeType: 'application/json',
          responseJsonSchema: geminiSchema(jsonSchema),
        }
        : {}),
    };
  }

  async generate(request: LlmRequest): Promise<LlmGeneration> {
    const controller = new AbortController();
    const timeoutMs = request.timeoutMs ?? this.timeoutMs;
    const timer = setTimeout(() => controller.abort(), timeoutMs);
    let response: Response;
    try {
      response = await this.fetchImpl(this.url(), {
        method: 'POST',
        signal: controller.signal,
        headers: {
          'content-type': 'application/json',
          'x-goog-api-key': this.options.apiKey,
        },
        body: JSON.stringify({
          systemInstruction: { parts: [{ text: this.system(request.messages) }] },
          contents: this.contents(request.messages),
          ...(request.tools
            ? {
              tools: [{
                functionDeclarations: request.tools.map((tool) => ({
                  name: tool.name,
                  description: tool.description,
                  parameters: geminiSchema(tool.input_schema),
                })),
              }],
            }
            : {}),
          generationConfig: this.generationConfig(request.jsonSchema, request.maxOutputTokens ?? 1600),
        }),
      });
    } catch (error) {
      if (controller.signal.aborted) throw new UpstreamTimeoutError();
      throw error;
    } finally {
      clearTimeout(timer);
    }

    if (response.status === 429 || response.status === 403) throw new ProviderBusyError();
    if (!response.ok) throw new Error(`Gemini request failed with ${response.status}`);
    const data = await response.json() as GeminiResponse;
    const parts = data.candidates?.[0]?.content?.parts ?? [];
    const text = parts
      .filter((part): part is { text: string } =>
        typeof part.text === 'string' && part.thought !== true)
      .map((part) => part.text)
      .join('\n')
      .trim();
    const toolCalls: LlmToolCall[] = [];
    for (const part of parts) {
      const call = part.functionCall;
      if (!call || typeof call.name !== 'string') continue;
      toolCalls.push({
        id: typeof call.id === 'string' && call.id.length > 0
          ? call.id
          : `gemini-${toolCalls.length + 1}`,
        name: call.name,
        input: call.args && typeof call.args === 'object' && !Array.isArray(call.args)
          ? call.args as Record<string, unknown>
          : {},
      });
    }
    return { provider: this.id, text, toolCalls, native: parts };
  }
}
