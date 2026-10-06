import {
  DebugTaskRead,
  DebugTaskSummary,
  DebugTraceInfo,
  DebugEventPage,
  DebugEventRecord,
  DebugToolDetail,
  DebugEvidenceMetadata,
  DebugModelCallIndex,
  DebugModelCallRead,
  DebugBudget,
  DebugTokenizerIdentity,
  DebugBudgetSelection,
  DebugBudgetSkipped,
  DebugUsage,
  DebugPreview,
} from '../contracts/DebugExecution';
import {
  obj,
  str,
  nullableString,
  num,
  int,
  nullableInt,
  bool,
  list,
  strings,
  one,
  utc,
  invalid,
} from './DebugValidation';

export function evidence(value: Object): DebugEvidenceMetadata {
  const raw = obj(value);
  return {
    documentVersionId: str(raw['documentVersionId'], true),
    chunkId: str(raw['chunkId'], true),
    title: str(raw['title']),
    publishedAt: raw['publishedAt'] === null ? null : utc(raw['publishedAt']),
    originalUrl: str(raw['originalUrl'], true),
  };
}
function trace(value: Object): DebugTraceInfo {
  const raw = obj(value);
  const result: DebugTraceInfo = {
    traceAvailability: one(raw['traceAvailability'], ['available', 'unavailable']) as
      | 'available'
      | 'unavailable',
    traceUnavailableReason:
      raw['traceUnavailableReason'] === null
        ? null
        : (one(raw['traceUnavailableReason'], [
            'no_task',
            'not_recorded',
            'expired_or_restarted',
          ]) as 'no_task' | 'not_recorded' | 'expired_or_restarted'),
    firstAvailableEventId: nullableInt(raw['firstAvailableEventId']),
    droppedEventCount: int(raw['droppedEventCount']),
    truncated: bool(raw['truncated']),
  };
  if (
    (result.traceAvailability === 'available') !== (result.traceUnavailableReason === null) ||
    result.firstAvailableEventId === 0
  ) {
    throw invalid();
  }
  return result;
}
function summary(value: Object, chatId: string): DebugTaskSummary {
  const raw = obj(value);
  const error = raw['error'] === null ? null : obj(raw['error']);
  const result: DebugTaskSummary = {
    chatId: str(raw['chatId'], true),
    taskId: str(raw['taskId'], true),
    requestId: str(raw['requestId'], true),
    parentTaskId: nullableString(raw['parentTaskId']),
    runtimeTaskId: nullableString(raw['runtimeTaskId']),
    revision: int(raw['revision']),
    status: one(raw['status'], ['running', 'stopping', 'completed', 'failed', 'cancelled']) as
      | 'running'
      | 'stopping'
      | 'completed'
      | 'failed'
      | 'cancelled',
    outcome:
      raw['outcome'] === null
        ? null
        : (one(raw['outcome'], ['reply', 'display', 'needs_clarification', 'no_evidence']) as
            | 'reply'
            | 'display'
            | 'needs_clarification'
            | 'no_evidence'),
    reason: raw['reason'] === null ? null : str(raw['reason']),
    runtimeReason: raw['runtimeReason'] === null ? null : str(raw['runtimeReason']),
    error:
      error === null
        ? null
        : {
            code: str(error['code'], true),
            message: str(error['message'], true),
          },
    canRetry: bool(raw['canRetry']),
    createdAt: utc(raw['createdAt']),
    updatedAt: utc(raw['updatedAt']),
  };
  if (
    result.chatId !== chatId ||
    (result.canRetry && result.status !== 'failed' && result.status !== 'cancelled')
  ) {
    throw invalid();
  }
  return result;
}
function callIndex(value: Object): DebugModelCallIndex {
  const raw = obj(value);
  return {
    callId: str(raw['callId'], true),
    stage: one(raw['stage'], ['route', 'learning', 'follow_up']) as
      | 'route'
      | 'learning'
      | 'follow_up',
    round: int(raw['round']),
    model: nullableString(raw['model']),
    startedAt: utc(raw['startedAt']),
    finishedAt: raw['finishedAt'] === null ? null : utc(raw['finishedAt']),
    status: one(raw['status'], ['running', 'succeeded', 'failed', 'cancelled', 'rejected']) as
      | 'running'
      | 'succeeded'
      | 'failed'
      | 'cancelled'
      | 'rejected',
  };
}
export function taskRead(value: Object, taskId?: string): DebugTaskRead {
  const raw = obj(value);
  const info = trace(value);
  const chatId = str(raw['chatId'], true);
  const task = raw['task'] === null ? null : summary(raw['task'], chatId);
  const calls = list(raw['modelCalls']).map((item: Object) => callIndex(item));
  const ids = new Set<string>();
  for (const call of calls) {
    if (ids.has(call.callId)) {
      throw invalid();
    }
    ids.add(call.callId);
  }
  if (
    (taskId !== undefined && (task === null || task.taskId !== taskId)) ||
    (task === null && (calls.length > 0 || info.traceUnavailableReason !== 'no_task'))
  ) {
    throw invalid();
  }
  return {
    chatId: chatId,
    task: task,
    serverInstanceId: str(raw['serverInstanceId'], true),
    checkedAt: utc(raw['checkedAt']),
    modelCalls: calls,
    modelCallsTruncated: bool(raw['modelCallsTruncated']),
    traceAvailability: info.traceAvailability,
    traceUnavailableReason: info.traceUnavailableReason,
    firstAvailableEventId: info.firstAvailableEventId,
    droppedEventCount: info.droppedEventCount,
    truncated: info.truncated,
  };
}
function tool(value: Object): DebugToolDetail {
  const raw = obj(value);
  return {
    name: str(raw['name'], true),
    inputSummary: str(raw['inputSummary']),
    validation: one(raw['validation'], ['not_checked', 'valid', 'invalid']) as
      | 'not_checked'
      | 'valid'
      | 'invalid',
    resultStatus:
      raw['resultStatus'] === null
        ? null
        : (one(raw['resultStatus'], ['running', 'succeeded', 'failed', 'cancelled']) as
            | 'running'
            | 'succeeded'
            | 'failed'
            | 'cancelled'),
    outputSummary: raw['outputSummary'] === null ? null : str(raw['outputSummary']),
    evidence: list(raw['evidence']).map((item: Object) => evidence(item)),
    truncated: bool(raw['truncated']),
  };
}
function event(value: Object, taskId: string): DebugEventRecord {
  const raw = obj(value);
  const result: DebugEventRecord = {
    eventId: int(raw['eventId']),
    occurredAt: utc(raw['occurredAt']),
    taskId: str(raw['taskId'], true),
    runtimeTaskId: nullableString(raw['runtimeTaskId']),
    stage: one(raw['stage'], ['route', 'learning', 'follow_up', 'settlement']) as
      | 'route'
      | 'learning'
      | 'follow_up'
      | 'settlement',
    kind: one(raw['kind'], [
      'route_resolved',
      'model_started',
      'model_finished',
      'tool_started',
      'tool_finished',
      'context_checked',
      'message_saved',
      'task_finished',
    ]) as
      | 'route_resolved'
      | 'model_started'
      | 'model_finished'
      | 'tool_started'
      | 'tool_finished'
      | 'context_checked'
      | 'message_saved'
      | 'task_finished',
    round: nullableInt(raw['round']),
    callId: nullableString(raw['callId']),
    summary: str(raw['summary']),
    elapsedMs: raw['elapsedMs'] === null ? null : num(raw['elapsedMs']),
    tool: raw['tool'] === null ? null : tool(raw['tool']),
  };
  const isTool = result.kind === 'tool_started' || result.kind === 'tool_finished';
  if (result.taskId !== taskId || result.eventId === 0 || isTool !== (result.tool !== null)) {
    throw invalid();
  }
  return result;
}
export function eventPage(
  value: Object,
  taskId: string,
  after: number,
  limit: number,
): DebugEventPage {
  const raw = obj(value);
  const info = trace(value);
  const events = list(raw['events']).map((item: Object) => event(item, taskId));
  let previous = after;
  for (const item of events) {
    if (item.eventId <= previous) {
      throw invalid();
    }
    previous = item.eventId;
  }
  const next = int(raw['nextAfter']);
  const more = bool(raw['hasMore']);
  if (
    str(raw['taskId'], true) !== taskId ||
    next !== previous ||
    events.length > limit ||
    (events.length === 0 && more) ||
    (info.traceAvailability === 'unavailable' && events.length > 0)
  ) {
    throw invalid();
  }
  return {
    chatId: str(raw['chatId'], true),
    taskId: taskId,
    serverInstanceId: str(raw['serverInstanceId'], true),
    checkedAt: utc(raw['checkedAt']),
    events: events,
    nextAfter: next,
    hasMore: more,
    traceAvailability: info.traceAvailability,
    traceUnavailableReason: info.traceUnavailableReason,
    firstAvailableEventId: info.firstAvailableEventId,
    droppedEventCount: info.droppedEventCount,
    truncated: info.truncated,
  };
}
function nullableNumber(value: Object | null | undefined): number | null {
  return value === null ? null : num(value);
}
function nullableBoolean(value: Object | null | undefined): boolean | null {
  return value === null ? null : bool(value);
}
function skipped(value: Object): DebugBudgetSkipped {
  const raw = obj(value);
  return {
    id: str(raw['id'], true),
    reason: one(raw['reason'], ['item_too_large', 'total_budget', 'count_limit']) as
      | 'item_too_large'
      | 'total_budget'
      | 'count_limit',
  };
}
function selection(value: Object): DebugBudgetSelection {
  const raw = obj(value);
  return {
    callId: str(raw['callId'], true),
    selected: strings(raw['selected']),
    skipped: list(raw['skipped']).map((item: Object) => skipped(item)),
  };
}
function tokenizerIdentity(value: Object | null | undefined): DebugTokenizerIdentity | null {
  if (value === null || value === undefined) {
    return null;
  }
  const raw = obj(value);
  for (const key of Object.keys(raw)) {
    if (!['profile', 'tokenizerRevision', 'templateRevision'].includes(key)) {
      throw invalid();
    }
  }
  return {
    profile: str(raw['profile'], true),
    tokenizerRevision: str(raw['tokenizerRevision'], true),
    templateRevision: str(raw['templateRevision'], true),
  };
}
function budget(value: Object): DebugBudget {
  const raw = obj(value);
  let components: Record<string, number> | null = null;
  if (raw['components'] !== null) {
    const values = obj(raw['components']);
    components = {};
    for (const key of Object.keys(values)) {
      components[key] = num(values[key]);
    }
  }
  return {
    estimatedInput: num(raw['estimatedInput']),
    inputLimit: num(raw['inputLimit']),
    removed: strings(raw['removed']),
    retained: strings(raw['retained']),
    estimatedBeforeTrimming: nullableNumber(raw['estimatedBeforeTrimming']),
    estimatedBeforeEvidenceSelection: nullableNumber(raw['estimatedBeforeEvidenceSelection']),
    reservedOutput: nullableNumber(raw['reservedOutput']),
    reservedProtocol: nullableNumber(raw['reservedProtocol']),
    estimateUnit:
      raw['estimateUnit'] === null
        ? null
        : (one(raw['estimateUnit'], ['utf8_bytes_with_overhead', 'estimator_units', 'tokens']) as
            | 'utf8_bytes_with_overhead'
            | 'estimator_units'
            | 'tokens'),
    estimatorKind:
      raw['estimatorKind'] === null
        ? null
        : (one(raw['estimatorKind'], ['utf8_bytes_conservative', 'injected', 'model_tokenizer']) as
            | 'utf8_bytes_conservative'
            | 'injected'
            | 'model_tokenizer'),
    tokenizer: tokenizerIdentity(raw['tokenizer']),
    componentsAreAdditive: nullableBoolean(raw['componentsAreAdditive']),
    componentsAreApproximate: nullableBoolean(raw['componentsAreApproximate']),
    components: components,
    evidenceSelection: list(raw['evidenceSelection']).map((item: Object) => selection(item)),
  };
}
function usage(value: Object): DebugUsage {
  const raw = obj(value);
  return {
    inputTokens: nullableInt(raw['inputTokens']),
    outputTokens: nullableInt(raw['outputTokens']),
    totalTokens: nullableInt(raw['totalTokens']),
  };
}
function preview(value: Object): DebugPreview {
  const raw = obj(value);
  return {
    source: one(raw['source'], ['provider_request', 'script_context']) as
      | 'provider_request'
      | 'script_context',
    submitted: bool(raw['submitted']),
    redacted: bool(raw['redacted']),
    redactedFields: strings(raw['redactedFields']),
    truncated: bool(raw['truncated']),
    originalBytes: int(raw['originalBytes']),
    text: str(raw['text']),
  };
}
export function modelCall(value: Object, taskId: string, callId: string): DebugModelCallRead {
  const raw = obj(value);
  const call = callIndex(raw['call']);
  if (str(raw['taskId'], true) !== taskId || call.callId !== callId) {
    throw invalid();
  }
  return {
    chatId: str(raw['chatId'], true),
    taskId: taskId,
    call: call,
    serverInstanceId: str(raw['serverInstanceId'], true),
    checkedAt: utc(raw['checkedAt']),
    elapsedMs: nullableNumber(raw['elapsedMs']),
    rejectionSource:
      raw['rejectionSource'] === null
        ? null
        : (one(raw['rejectionSource'], ['local', 'provider']) as 'local' | 'provider'),
    stateVersion: nullableInt(raw['stateVersion']),
    evidence: list(raw['evidence']).map((item: Object) => evidence(item)),
    budget: raw['budget'] === null ? null : budget(raw['budget']),
    usage: raw['usage'] === null ? null : usage(raw['usage']),
    preview: raw['preview'] === null ? null : preview(raw['preview']),
  };
}
