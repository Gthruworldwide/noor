import { executeTool, TOOL_DEFINITIONS } from './tools';
import {
  DEFAULT_TIMEOUT_MS,
  MAX_TOOL_CALLS,
  ToolLimitError,
  UnknownToolError,
  type ReferenceStore,
  type ToolCall,
  type ToolRow,
} from './types';

export const ASTRO_SYSTEM_PROMPT = `استخدم الأدوات لكل رقم أو تاريخ. لا تحسب ولا تقدّر ولا تتذكر أي قيمة فلكية بنفسك. ابحث عن المعادلة المناسبة بـ lookup_reference ثم نفّذ بالأدوات، وربط عدة أدوات إذا لزم. إذا لم تكفِ الأدوات قل ذلك. اشرح المعنى الفلكي الفيزيائي فقط (مثل: تربيع المريخ = مريخ يبعد 90° عن الشمس في السماء)، ولا تفسيرًا تنجيميًا أو شخصيًا أو توقعًا.`;

type ContentBlock =
  | { type: 'text'; text: string }
  | { type: 'tool_use'; id: string; name: string; input: Record<string, unknown> }
  | { type: 'tool_result'; tool_use_id: string; content: string; is_error?: boolean };

interface Message {
  role: 'user' | 'assistant';
  content: string | ContentBlock[];
}

interface AnthropicResponse {
  content?: ContentBlock[];
  stop_reason?: string;
}

export interface AstroLoopResult {
  results: ToolRow[];
  explanation: string;
  toolCallCount: number;
}

export interface AstroLoopOptions {
  question: string;
  apiKey: string;
  model: string;
  references: ReferenceStore;
  fetchImpl?: typeof fetch;
  timeoutMs?: number;
}

const finalText = (blocks: ContentBlock[]): string =>
  blocks
    .filter((block): block is { type: 'text'; text: string } => block.type === 'text')
    .map((block) => block.text)
    .join('\n')
    .trim();

/** Deterministic tool-use loop: the model never supplies a numeric value itself. */
export async function runAstronomyLoop(options: AstroLoopOptions): Promise<AstroLoopResult> {
  const {
    question, apiKey, model, references,
    fetchImpl = fetch,
    timeoutMs = DEFAULT_TIMEOUT_MS,
  } = options;
  const deadline = Date.now() + timeoutMs;
  const messages: Message[] = [{ role: 'user', content: question }];
  const results: ToolRow[] = [];
  let toolCallCount = 0;

  for (;;) {
    if (Date.now() >= deadline) throw new ToolLimitError('انتهت مهلة الحساب الفلكي.');
    const remaining = deadline - Date.now();
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), remaining);
    let response: Response;
    try {
      response = await fetchImpl('https://api.anthropic.com/v1/messages', {
        method: 'POST',
        signal: controller.signal,
        headers: {
          'content-type': 'application/json',
          'x-api-key': apiKey,
          'anthropic-version': '2023-06-01',
        },
        body: JSON.stringify({
          model,
          max_tokens: 1600,
          system: ASTRO_SYSTEM_PROMPT,
          tools: TOOL_DEFINITIONS,
          tool_choice: { type: 'auto' },
          messages,
        }),
      });
    } finally {
      clearTimeout(timer);
    }

    if (!response.ok) throw new Error(`Anthropic request failed with ${response.status}`);
    const data = await response.json() as AnthropicResponse;
    const blocks = Array.isArray(data.content) ? data.content : [];
    const assistantBlocks = blocks.filter(
      (block): block is ContentBlock => block.type === 'text' || block.type === 'tool_use',
    );
    if (assistantBlocks.length === 0) {
      return { results, explanation: '', toolCallCount };
    }
    messages.push({ role: 'assistant', content: assistantBlocks });

    const requested = assistantBlocks.filter(
      (block): block is { type: 'tool_use'; id: string; name: string; input: Record<string, unknown> } =>
        block.type === 'tool_use',
    );
    if (requested.length === 0 || data.stop_reason !== 'tool_use') {
      return { results, explanation: finalText(assistantBlocks), toolCallCount };
    }

    const toolResults: ContentBlock[] = [];
    for (const call of requested) {
      if (toolCallCount >= MAX_TOOL_CALLS) throw new ToolLimitError('تم تجاوز حد استدعاءات الأدوات.');
      if (!(TOOL_DEFINITIONS as readonly { name: string }[]).some((tool) => tool.name === call.name)) {
        throw new UnknownToolError(`Unknown tool: ${call.name}`);
      }
      const input = call.input && typeof call.input === 'object' && !Array.isArray(call.input)
        ? call.input as Record<string, unknown>
        : {};
      const typedCall: ToolCall = { id: call.id, name: call.name, input };
      const outcome = executeTool(typedCall.name, typedCall.input, references);
      toolCallCount += 1;
      if (outcome.ok) {
        results.push({
          callId: typedCall.id,
          tool: typedCall.name as ToolRow['tool'],
          params: typedCall.input,
          raw: outcome.raw,
          reference: outcome.reference,
        });
        toolResults.push({
          type: 'tool_result',
          tool_use_id: typedCall.id,
          content: JSON.stringify({ raw: outcome.raw, reference: outcome.reference }),
        });
      } else {
        toolResults.push({
          type: 'tool_result',
          tool_use_id: typedCall.id,
          content: outcome.error,
          is_error: true,
        });
      }
    }
    messages.push({ role: 'user', content: toolResults });
  }
}
