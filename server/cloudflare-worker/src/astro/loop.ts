import { ASTRO_SYSTEM_PROMPT } from '../llm/prompts';
import type { LlmOrchestrator } from '../llm/orchestrator';
import type { LlmMessage } from '../llm/types';
import { validateAstronomyGeneration } from '../llm/validation';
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

export { ASTRO_SYSTEM_PROMPT };

export interface AstroLoopResult {
  results: ToolRow[];
  explanation: string;
  toolCallCount: number;
}

export interface AstroLoopOptions {
  question: string;
  llm: LlmOrchestrator;
  references: ReferenceStore;
  timeoutMs?: number;
}

/** Deterministic tool-use loop shared by every provider: numbers come only from tools. */
export async function runAstronomyLoop(options: AstroLoopOptions): Promise<AstroLoopResult> {
  const {
    question, llm, references,
    timeoutMs = DEFAULT_TIMEOUT_MS,
  } = options;
  const deadline = Date.now() + timeoutMs;
  const tools = TOOL_DEFINITIONS.map((tool) => ({
    name: tool.name,
    description: tool.description,
    input_schema: tool.input_schema,
  }));
  const messages: LlmMessage[] = [
    { role: 'system', text: ASTRO_SYSTEM_PROMPT },
    { role: 'user', text: question },
  ];
  const results: ToolRow[] = [];
  let toolCallCount = 0;

  for (;;) {
    if (Date.now() >= deadline) throw new ToolLimitError('انتهت مهلة الحساب الفلكي.');
    const remaining = deadline - Date.now();
    let generation;
    try {
      generation = await llm.generate({
        messages,
        tools,
        maxOutputTokens: 1600,
        timeoutMs: remaining,
        validate: (candidate) => {
          if (candidate.toolCalls.length === 0) validateAstronomyGeneration(candidate);
        },
      });
    } catch (error) {
      // A local deadline abort stays a tool-limit (429), not a provider outage.
      if (Date.now() >= deadline) throw new ToolLimitError('انتهت مهلة الحساب الفلكي.');
      throw error;
    }

    // Gemini thought signatures live in `native`; echo them back unchanged.
    messages.push({
      role: 'assistant',
      text: generation.text,
      toolCalls: generation.toolCalls,
      native: generation.native,
    });

    if (generation.toolCalls.length === 0) {
      return {
        results,
        explanation: generation.text.trim(),
        toolCallCount,
      };
    }

    for (const call of generation.toolCalls) {
      if (toolCallCount >= MAX_TOOL_CALLS) {
        throw new ToolLimitError('تم تجاوز حد استدعاءات الأدوات.');
      }
      if (!TOOL_DEFINITIONS.some((tool) => tool.name === call.name)) {
        throw new UnknownToolError(`Unknown tool: ${call.name}`);
      }
      const typedCall: ToolCall = {
        id: call.id,
        name: call.name,
        input: call.input,
      };
      const outcome = executeTool(typedCall.name, typedCall.input, references);
      toolCallCount += 1;
      messages.push({
        role: 'tool',
        callId: typedCall.id,
        name: typedCall.name,
        result: outcome.ok
          ? { raw: outcome.raw, reference: outcome.reference }
          : { error: outcome.error },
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
  }
}
