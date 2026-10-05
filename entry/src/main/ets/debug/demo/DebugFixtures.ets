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
