import { DebugTaskRead, DebugModelCallRead } from '../contracts/DebugExecution';
export const fixtureTime: string = '2026-10-05T00:00:00.000Z';
export function emptyTask(chatId: string): DebugTaskRead {
  return {
    chatId: chatId,
    task: null,
    serverInstanceId: 'fake-debug',
    checkedAt: fixtureTime,
    modelCalls: [],
    modelCallsTruncated: false,
    traceAvailability: 'unavailable',
    traceUnavailableReason: 'no_task',
    firstAvailableEventId: null,
    droppedEventCount: 0,
    truncated: false,
  };
}
export function scriptCall(chatId: string, truncated: boolean = false): DebugModelCallRead {
  return {
    chatId: chatId,
    taskId: 'fake-task',
    serverInstanceId: 'fake-debug',
    checkedAt: fixtureTime,
    call: {
      callId: 'fake-call',
      stage: 'learning',
      round: 1,
      model: 'script',
      startedAt: fixtureTime,
      finishedAt: fixtureTime,
      status: 'succeeded',
    },
    elapsedMs: 5,
    rejectionSource: null,
    stateVersion: null,
    evidence: [],
    budget: null,
    usage: null,
    preview: {
      source: 'script_context',
      submitted: true,
      redacted: true,
      redactedFields: ['credentials'],
      truncated: truncated,
      originalBytes: 128,
      text: '模拟学习上下文',
    },
  };
}

/** Token and legacy byte samples retain unknown supplier usage. */
export function budgetCall(chatId: string, legacy: boolean = false): DebugModelCallRead {
  const read = scriptCall(chatId);
  read.budget = {
    estimatedInput: 1200,
    inputLimit: 11264,
    removed: [],
    retained: [],
    estimatedBeforeTrimming: 1200,
    estimatedBeforeEvidenceSelection: 1200,
    reservedOutput: 4096,
    reservedProtocol: 1024,
    estimateUnit: legacy ? 'utf8_bytes_with_overhead' : 'tokens',
    estimatorKind: legacy ? 'utf8_bytes_conservative' : 'model_tokenizer',
    tokenizer: legacy
      ? null
      : {
          profile: 'deepseek-v41-text',
          tokenizerRevision: '8cadfede7063c896b944e7bae05daa3549ae97ea',
          templateRevision: 'visible-fields-v1-approximate',
        },
    componentsAreAdditive: false,
    componentsAreApproximate: true,
    components: null,
    evidenceSelection: [],
  };
  return read;
}
