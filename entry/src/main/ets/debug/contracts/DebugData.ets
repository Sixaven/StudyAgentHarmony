export interface DebugCapabilities {
  environment: true;
  execution: boolean;
  learningContext: true;
  resetLearning: true;
}
export interface DebugEnvironment {
  protocolVersion: '0.4';
  debugProtocolVersion: '1.0';
  serverInstanceId: string;
  checkedAt: string;
  serviceMode: 'read' | 'script' | 'real';
  engine: 'manual' | 'langchain' | null;
  model: string | null;
  debugEnabled: true;
  capabilities: DebugCapabilities;
}
export interface DebugScope {
  topicId: string;
  sessionId: string;
}
export interface DebugSession {
  sessionId: string;
  topicId: string;
  topicName: string;
  status: 'in_progress' | 'awaiting_answer' | 'interrupted' | 'failed' | 'completed';
  availableMinutes: number;
  goal: string;
}
export interface DebugStep {
  stepId: string;
  sequence: number;
  kind: 'explanation' | 'question' | 'practice' | 'feedback' | 'summary';
  status: 'awaiting_answer' | 'completed';
  content: string;
  hasEvaluation: boolean;
}
export interface DebugMastery {
  level: number;
  lastLearnedAt: string;
  updatedAt: string;
}
export interface DebugReview {
  reviewTaskId: string;
  dueAt: string;
  reason: string;
  status: 'pending';
}
export interface DebugLearning {
  session: DebugSession;
  currentStep: DebugStep | null;
  mastery: DebugMastery | null;
  pendingReview: DebugReview | null;
  truncated: boolean;
}
export interface DebugLearningContext {
  chatId: string;
  checkedAt: string;
  scope: DebugScope | null;
  stateVersion: number | null;
  learning: DebugLearning | null;
}
export interface DebugResetRequest {
  requestId: string;
  expectedChatId: string;
}
export interface DebugResetCompleted {
  requestId: string;
  status: 'completed';
  previousChatId: string;
  chatId: string;
  completedAt: string;
}
export interface DebugResetRunning {
  requestId: string;
  expectedChatId: string;
  status: 'running';
  phase: 'stopping' | 'clearing';
}
export type DebugResetReceipt = DebugResetCompleted | DebugResetRunning;
