import { geminiGenerateUrl } from '../env';
import { ProviderBusyError } from '../errors';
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

interface GeminiFunctionCall {
  name?: unknown;
  args?: unknown;
  id?: unknown;
}

interface GeminiFunctionResponse {
  name: string;
  response: Record<string, unknown>;
  id?: string;
}

interface GeminiPart {
  text?: unknown;
  thought?: unknown;
  functionCall?: GeminiFunctionCall;
  functionResponse?: GeminiFunctionResponse;
  [key: string]: unknown;
}

interface GeminiContent {
  role: 'user' | 'model' | 'function';
  parts: GeminiPart[];
}

interface GeminiResponse {
  candidates?: Array<{
    content?: { parts?: GeminiPart[] };
    finishReason?: string;
  }>;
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

/** Gemini accepts a subset of OpenAPI Schema, not every JSON Schema keyword. */
const GEMINI_SCHEMA_FIELDS = new Set([
  'type', 'format', 'title', 'description', 'nullable', 'enum', 'items',
  'maxItems', 'minItems', 'properties', 'required', 'minProperties',
  'maxProperties', 'minimum', 'maximum', 'minLength', 'maxLength', 'pattern',
  'example', 'anyOf', 'propertyOrdering', 'default',
]);

function geminiSchema(schema: unknown): Record<string, unknown> {
  if (!schema || typeof schema !== 'object' || Array.isArray(schema)) return {};
  const source = schema as Record<string, unknown>;
  const result: Record<string, unknown> = {};
  for (const field of GEMINI_SCHEMA_FIELDS) {
    if (field in source) result[field] = source[field];
  }
  // Gemini's `enum` is a string array; numeric choices stay enforced by executeTool.
  if (Array.isArray(source.enum) && source.enum.some((value) => typeof value !== 'string')) {
    delete result.enum;
  }
  if (source.properties && typeof source.properties === 'object' && !Array.isArray(source.properties)) {
    result.properties = Object.fromEntries(
      Object.entries(source.properties as Record<string, unknown>)
        .map(([name, property]) => [name, geminiSchema(property)]),
    );
  }
  if (source.items) result.items = geminiSchema(source.items);
  if (Array.isArray(source.anyOf)) result.anyOf = source.anyOf.map(geminiSchema);
  return result;
}

/** The same 25 verified tools, expressed as Gemini function declarations. */
export const GEMINI_TOOLS = Object.freeze([{
  functionDeclarations: TOOL_DEFINITIONS.map((tool) => ({
    name: tool.name,
    description: tool.description,
    parameters: geminiSchema(tool.input_schema),
  })),
}]);

const finalText = (parts: GeminiPart[]): string =>
  parts
    .filter((part): part is { text: string } =>
      typeof part.text === 'string' && part.thought !== true)
    .map((part) => part.text)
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
  const contents: GeminiContent[] = [{ role: 'user', parts: [{ text: question }] }];
  const results: ToolRow[] = [];
  let toolCallCount = 0;

  for (;;) {
    if (Date.now() >= deadline) throw new ToolLimitError('انتهت مهلة الحساب الفلكي.');
    const remaining = deadline - Date.now();
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), remaining);
    let response: Response;
    try {
      response = await fetchImpl(geminiGenerateUrl(model), {
        method: 'POST',
        signal: controller.signal,
        headers: {
          'content-type': 'application/json',
          'x-goog-api-key': apiKey,
        },
        body: JSON.stringify({
          systemInstruction: { parts: [{ text: ASTRO_SYSTEM_PROMPT }] },
          contents,
          tools: GEMINI_TOOLS,
          generationConfig: { maxOutputTokens: 1600 },
        }),
      });
    } catch (error) {
      // A deadline abort must surface as a tool-limit (429), not a provider failure.
      if (controller.signal.aborted) throw new ToolLimitError('انتهت مهلة الحساب الفلكي.');
      throw error;
    } finally {
      clearTimeout(timer);
    }

    if (response.status === 429) throw new ProviderBusyError();
    if (!response.ok) throw new Error(`Gemini request failed with ${response.status}`);
    const data = await response.json() as GeminiResponse;
    const parts = data.candidates?.[0]?.content?.parts ?? [];
    if (parts.length === 0) {
      return { results, explanation: '', toolCallCount };
    }
    // Echo model parts unchanged: Gemini 2.5 thought signatures must survive the round trip.
    contents.push({ role: 'model', parts });

    const requested = parts.filter(
      (part): part is GeminiPart & { functionCall: GeminiFunctionCall } =>
        part.functionCall !== undefined && typeof part.functionCall.name === 'string',
    );
    if (requested.length === 0) {
      return { results, explanation: finalText(parts), toolCallCount };
    }

    const functionResponses: GeminiPart[] = [];
    for (const part of requested) {
      if (toolCallCount >= MAX_TOOL_CALLS) throw new ToolLimitError('تم تجاوز حد استدعاءات الأدوات.');
      const name = part.functionCall.name as string;
      if (!TOOL_DEFINITIONS.some((tool) => tool.name === name)) {
        throw new UnknownToolError(`Unknown tool: ${name}`);
      }
      const input = part.functionCall.args && typeof part.functionCall.args === 'object' && !Array.isArray(part.functionCall.args)
        ? part.functionCall.args as Record<string, unknown>
        : {};
      const hasCallId = typeof part.functionCall.id === 'string' && part.functionCall.id.length > 0;
      const callId = hasCallId ? part.functionCall.id as string : `gemini-${toolCallCount + 1}`;
      const typedCall: ToolCall = { id: callId, name, input };
      const outcome = executeTool(typedCall.name, typedCall.input, references);
      toolCallCount += 1;

      functionResponses.push({
        functionResponse: {
          name,
          response: outcome.ok
            ? { raw: outcome.raw, reference: outcome.reference }
            : { error: outcome.error },
          ...(hasCallId ? { id: part.functionCall.id as string } : {}),
        },
      });
      if (outcome.ok) {
        results.push({
          callId: typedCall.id,
          tool: typedCall.name as ToolRow['tool'],
          params: typedCall.input,
          raw: outcome.raw,
          reference: outcome.reference,
        });
      }
    }
    contents.push({ role: 'function', parts: functionResponses });
  }
}
