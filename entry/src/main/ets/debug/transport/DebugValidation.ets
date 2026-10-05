import { DebugServiceError } from '../contracts/DebugService';
import {
  DebugEnvironment,
  DebugCapabilities,
  DebugLearningContext,
  DebugLearning,
  DebugSession,
  DebugStep,
  DebugMastery,
  DebugReview,
} from '../contracts/DebugData';

export function invalid(): DebugServiceError {
  return new DebugServiceError('protocol_error', '调试响应与接口契约不一致。');
}
export function obj(value: Object | null | undefined): Record<string, Object> {
  if (value === null || typeof value !== 'object' || Array.isArray(value)) {
    throw invalid();
  }
  return value as Record<string, Object>;
}
export function str(value: Object | null | undefined, nonempty: boolean = false): string {
  if (typeof value !== 'string' || (nonempty && value.length === 0)) {
    throw invalid();
  }
  return value as string;
}
export function nullableString(value: Object | null | undefined): string | null {
  return value === null ? null : str(value, true);
}
export function bool(value: Object | null | undefined): boolean {
  if (typeof value !== 'boolean') {
    throw invalid();
  }
  return value as boolean;
}
export function num(value: Object | null | undefined): number {
  if (typeof value !== 'number' || !Number.isFinite(value) || (value as number) < 0) {
    throw invalid();
  }
  return value as number;
}
export function int(value: Object | null | undefined): number {
  const result = num(value);
  if (!Number.isSafeInteger(result)) {
    throw invalid();
  }
  return result;
}
export function nullableInt(value: Object | null | undefined): number | null {
  return value === null ? null : int(value);
}
export function list(value: Object | null | undefined): Object[] {
  if (!Array.isArray(value)) {
    throw invalid();
  }
  return value as Object[];
}
export function strings(value: Object | null | undefined): string[] {
  return list(value).map((item: Object) => str(item));
}
export function one(value: Object | null | undefined, choices: string[]): string {
  const result = str(value);
  if (!choices.includes(result)) {
    throw invalid();
  }
  return result;
}
export function utc(value: Object | null | undefined): string {
  const result = str(value, true);
  if (
    !/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d+)?Z$/.test(result) ||
    !Number.isFinite(Date.parse(result))
  ) {
    throw invalid();
  }
  return result;
}
export function json(raw: string): Record<string, Object> {
  try {
    return obj(JSON.parse(raw) as Object);
  } catch {
    throw invalid();
  }
}
export function environment(value: Object): DebugEnvironment {
  const raw = obj(value);
  const caps = obj(raw['capabilities']);
  one(raw['protocolVersion'], ['0.4']);
  one(raw['debugProtocolVersion'], ['1.0']);
  if (
    !bool(raw['debugEnabled']) ||
    !bool(caps['environment']) ||
    !bool(caps['learningContext']) ||
    !bool(caps['resetLearning'])
  ) {
    throw invalid();
  }
  const capabilities: DebugCapabilities = {
    environment: true,
    execution: bool(caps['execution']),
    learningContext: true,
    resetLearning: true,
  };
  const mode = one(raw['serviceMode'], ['read', 'script', 'real']) as 'read' | 'script' | 'real';
  const engine =
    raw['engine'] === null
      ? null
      : (one(raw['engine'], ['manual', 'langchain']) as 'manual' | 'langchain');
  const model = nullableString(raw['model']);
  if (
    (mode === 'read' && (engine !== null || model !== null || capabilities.execution)) ||
    (mode !== 'read' && (engine === null || model === null || !capabilities.execution))
  ) {
    throw invalid();
  }
  return {
    protocolVersion: '0.4',
    debugProtocolVersion: '1.0',
    serverInstanceId: str(raw['serverInstanceId'], true),
    checkedAt: utc(raw['checkedAt']),
    serviceMode: mode,
    engine: engine,
    model: model,
    debugEnabled: true,
    capabilities: capabilities,
  };
}
function session(value: Object): DebugSession {
  const raw = obj(value);
  const minutes = int(raw['availableMinutes']);
  if (minutes === 0) {
    throw invalid();
  }
  return {
    sessionId: str(raw['sessionId'], true),
    topicId: str(raw['topicId'], true),
    topicName: str(raw['topicName']),
    status: one(raw['status'], [
      'in_progress',
      'awaiting_answer',
      'interrupted',
      'failed',
      'completed',
    ]) as 'in_progress' | 'awaiting_answer' | 'interrupted' | 'failed' | 'completed',
    availableMinutes: minutes,
    goal: str(raw['goal']),
  };
}
function step(value: Object): DebugStep {
  const raw = obj(value);
  return {
    stepId: str(raw['stepId'], true),
    sequence: int(raw['sequence']),
    kind: one(raw['kind'], ['explanation', 'question', 'practice', 'feedback', 'summary']) as
      | 'explanation'
      | 'question'
      | 'practice'
      | 'feedback'
      | 'summary',
    status: one(raw['status'], ['awaiting_answer', 'completed']) as 'awaiting_answer' | 'completed',
    content: str(raw['content']),
    hasEvaluation: bool(raw['hasEvaluation']),
  };
}
function mastery(value: Object): DebugMastery {
  const raw = obj(value);
  const level = int(raw['level']);
  if (level > 4) {
    throw invalid();
  }
  return {
    level: level,
    lastLearnedAt: utc(raw['lastLearnedAt']),
    updatedAt: utc(raw['updatedAt']),
  };
}
function review(value: Object): DebugReview {
  const raw = obj(value);
  one(raw['status'], ['pending']);
  return {
    reviewTaskId: str(raw['reviewTaskId'], true),
    dueAt: utc(raw['dueAt']),
    reason: str(raw['reason']),
    status: 'pending',
  };
}
export function learningContext(value: Object): DebugLearningContext {
  const raw = obj(value);
  const result: DebugLearningContext = {
    chatId: str(raw['chatId'], true),
    checkedAt: utc(raw['checkedAt']),
    scope: null,
    stateVersion: nullableInt(raw['stateVersion']),
    learning: null,
  };
  if (raw['scope'] === null && raw['learning'] === null && result.stateVersion === null) {
    return result;
  }
  const scope = obj(raw['scope']);
  const learning = obj(raw['learning']);
  const data: DebugLearning = {
    session: session(learning['session']),
    currentStep: learning['currentStep'] === null ? null : step(learning['currentStep']),
    mastery: learning['mastery'] === null ? null : mastery(learning['mastery']),
    pendingReview: learning['pendingReview'] === null ? null : review(learning['pendingReview']),
    truncated: bool(learning['truncated']),
  };
  result.scope = { topicId: str(scope['topicId'], true), sessionId: str(scope['sessionId'], true) };
  if (
    result.stateVersion === null ||
    result.scope.topicId !== data.session.topicId ||
    result.scope.sessionId !== data.session.sessionId
  ) {
    throw invalid();
  }
  result.learning = data;
  return result;
}
