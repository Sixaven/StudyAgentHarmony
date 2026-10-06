export interface DebugTraceEvent {
  eventId: number; // 一个外部任务内严格递增，与聊天 revision 无关。
  occurredAt: string; // UTC ISO 8601。
  taskId: string;
  runtimeTaskId: string | null;
  stage: 'route' | 'learning' | 'follow_up' | 'settlement';
  kind:
    | 'route_resolved'
    | 'model_started'
    | 'model_finished'
    | 'tool_started'
    | 'tool_finished'
    | 'context_checked'
    | 'message_saved'
    | 'task_finished';
  round: number | null;
  callId: string | null;
  summary: string;
  elapsedMs: number | null;
}

export interface DebugTaskSummary {
  chatId: string;
  taskId: string;
  requestId: string;
  parentTaskId: string | null;
  runtimeTaskId: string | null;
  revision: number;
  status: 'running' | 'stopping' | 'completed' | 'failed' | 'cancelled';
  outcome: 'reply' | 'display' | 'needs_clarification' | 'no_evidence' | null;
  reason: string | null;
  runtimeReason: string | null;
  error: DebugErrorDetail | null;
  canRetry: boolean;
  createdAt: string;
  updatedAt: string;
}

export interface DebugTraceInfo {
  traceAvailability: 'available' | 'unavailable';
  traceUnavailableReason: 'no_task' | 'not_recorded' | 'expired_or_restarted' | null;
  firstAvailableEventId: number | null;
  droppedEventCount: number;
  truncated: boolean;
}

export interface DebugTaskRead extends DebugTraceInfo {
  chatId: string;
  task: DebugTaskSummary | null;
  serverInstanceId: string;
  checkedAt: string;
  modelCalls: DebugModelCallIndex[];
  modelCallsTruncated: boolean;
}

export interface DebugEventPage extends DebugTraceInfo {
  chatId: string;
  taskId: string;
  serverInstanceId: string;
  checkedAt: string;
  events: DebugEventRecord[];
  nextAfter: number;
  hasMore: boolean;
}

export interface DebugEventRecord extends DebugTraceEvent {
  tool: DebugToolDetail | null;
}

export interface DebugToolDetail {
  name: string;
  inputSummary: string;
  validation: 'not_checked' | 'valid' | 'invalid';
  resultStatus: 'running' | 'succeeded' | 'failed' | 'cancelled' | null;
  outputSummary: string | null;
  evidence: DebugEvidenceMetadata[];
  truncated: boolean;
}

export interface DebugEvidenceMetadata {
  documentVersionId: string;
  chunkId: string;
  title: string;
  publishedAt: string | null;
  originalUrl: string;
}

export interface DebugModelCallIndex {
  callId: string;
  stage: 'route' | 'learning' | 'follow_up';
  round: number;
  model: string | null;
  startedAt: string;
  finishedAt: string | null;
  status: 'running' | 'succeeded' | 'failed' | 'cancelled' | 'rejected';
}

export interface DebugModelCallRead {
  chatId: string;
  taskId: string;
  serverInstanceId: string;
  checkedAt: string;
  call: DebugModelCallIndex;
  elapsedMs: number | null;
  rejectionSource: 'local' | 'provider' | null;
  stateVersion: number | null;
  evidence: DebugEvidenceMetadata[];
  budget: DebugBudget | null;
  usage: DebugUsage | null;
  preview: DebugPreview | null;
}

export interface DebugBudget {
  estimatedInput: number;
  inputLimit: number;
  removed: string[];
  retained: string[];
  estimatedBeforeTrimming: number | null;
  estimatedBeforeEvidenceSelection: number | null;
  reservedOutput: number | null;
  reservedProtocol: number | null;
  estimateUnit: 'utf8_bytes_with_overhead' | 'estimator_units' | 'tokens' | null;
  estimatorKind: 'utf8_bytes_conservative' | 'injected' | 'model_tokenizer' | null;
  tokenizer?: DebugTokenizerIdentity | null;
  componentsAreAdditive: boolean | null;
  componentsAreApproximate: boolean | null;
  components: Record<string, number> | null;
  evidenceSelection: DebugBudgetSelection[];
}

export interface DebugUsage {
  inputTokens: number | null;
  outputTokens: number | null;
  totalTokens: number | null;
}
export interface DebugPreview {
  source: 'provider_request' | 'script_context';
  submitted: boolean;
  redacted: boolean;
  redactedFields: string[];
  truncated: boolean;
  originalBytes: number;
  text: string;
}
export interface DebugBudgetSkipped {
  id: string;
  reason: 'item_too_large' | 'total_budget' | 'count_limit';
}
export interface DebugBudgetSelection {
  callId: string;
  selected: string[];
  skipped: DebugBudgetSkipped[];
}

export interface DebugErrorDetail {
  code: string;
  message: string;
}

export interface DebugTokenizerIdentity {
  profile: string;
  tokenizerRevision: string;
  templateRevision: string;
}
