import {
  DebugEnvironment,
  DebugLearningContext,
  DebugResetRequest,
  DebugResetCompleted,
  DebugResetReceipt,
} from './DebugData';
import { DebugTaskRead, DebugEventPage, DebugModelCallRead } from './DebugExecution';
export interface DebugService {
  environment(): Promise<DebugEnvironment>;
  latestTask(): Promise<DebugTaskRead>;
  task(taskId: string): Promise<DebugTaskRead>;
  events(taskId: string, after?: number, limit?: number): Promise<DebugEventPage>;
  learningContext(): Promise<DebugLearningContext>;
  modelCall(taskId: string, callId: string): Promise<DebugModelCallRead>;
  reset(request: DebugResetRequest): Promise<DebugResetCompleted>;
  resetReceipt(requestId: string, expectedChatId: string): Promise<DebugResetReceipt>;
}
export class DebugServiceError extends Error {
  code: string;
  status: number;
  resultUnknown: boolean;
  constructor(code: string, message: string, status: number = 0, resultUnknown: boolean = false) {
    super(message);
    this.code = code;
    this.status = status;
    this.resultUnknown = resultUnknown;
  }
}
