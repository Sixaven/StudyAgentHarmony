import { ChatServiceError } from '../../chat/contracts/ChatService';
import { FakeChatService } from '../../chat/demo/FakeChatService';
import { DebugService, DebugServiceError } from '../contracts/DebugService';
import {
  DebugEnvironment,
  DebugLearningContext,
  DebugResetRequest,
  DebugResetCompleted,
  DebugResetReceipt,
} from '../contracts/DebugData';
import {
  DebugTaskRead,
  DebugTaskSummary,
  DebugErrorDetail,
  DebugEventPage,
  DebugModelCallRead,
} from '../contracts/DebugExecution';
import { emptyTask, fixtureTime } from './DebugFixtures';
export class FakeDebugService implements DebugService {
  private chat: FakeChatService;
  private receipts: Map<string, DebugResetCompleted> = new Map();
  private pendingReset: DebugResetRequest | null = null;
  holdNextReset: boolean = false;
  loseNextResetResponse: boolean = false;
  constructor(chat: FakeChatService) {
    this.chat = chat;
  }
  async environment(): Promise<DebugEnvironment> {
    return {
      protocolVersion: '0.4',
      debugProtocolVersion: '1.0',
      serverInstanceId: 'fake-debug',
      checkedAt: fixtureTime,
      serviceMode: 'script',
      engine: 'manual',
      model: 'fake-script',
      debugEnabled: true,
      capabilities: {
        environment: true,
        execution: true,
        learningContext: true,
        resetLearning: true,
      },
    };
  }
  async latestTask(): Promise<DebugTaskRead> {
    const snapshot = await this.chat.loadChat();
    const result = emptyTask(snapshot.chatId);
    const task = snapshot.activeTask ?? snapshot.latestTask;
    if (task !== null) {
      let error: DebugErrorDetail | null = null;
      if (task.error !== null) {
        error = { code: task.error.code, message: task.error.message };
      }
      const summary: DebugTaskSummary = {
        chatId: task.chatId,
        taskId: task.taskId,
        requestId: task.requestId,
        parentTaskId: null,
        runtimeTaskId: null,
        revision: task.revision,
        status: task.status,
        outcome: task.outcome,
        reason: task.reason,
        runtimeReason: task.runtimeReason,
        error: error,
        canRetry: task.canRetry,
        createdAt: fixtureTime,
        updatedAt: fixtureTime,
      };
      result.task = summary;
      result.traceUnavailableReason = 'not_recorded';
    }
    return result;
  }
  async task(taskId: string): Promise<DebugTaskRead> {
    const result = await this.latestTask();
    if (result.task === null || result.task.taskId !== taskId) {
      throw new DebugServiceError('not_found', '模拟任务不存在。', 404);
    }
    return result;
  }
  async events(taskId: string, after: number = 0, limit: number = 50): Promise<DebugEventPage> {
    const read = await this.task(taskId);
    return {
      chatId: read.chatId,
      taskId: taskId,
      serverInstanceId: read.serverInstanceId,
      checkedAt: read.checkedAt,
      events: [],
      nextAfter: after,
      hasMore: false,
      traceAvailability: 'unavailable',
      traceUnavailableReason: 'not_recorded',
      firstAvailableEventId: null,
      droppedEventCount: 0,
      truncated: false,
    };
  }
  async learningContext(): Promise<DebugLearningContext> {
    const snapshot = await this.chat.loadChat();
    return {
      chatId: snapshot.chatId,
      checkedAt: fixtureTime,
      scope: null,
      stateVersion: null,
      learning: null,
    };
  }
  async modelCall(taskId: string, callId: string): Promise<DebugModelCallRead> {
    throw new DebugServiceError('trace_unavailable', '模拟服务未捕获该调用。', 404);
  }
  private complete(request: DebugResetRequest): DebugResetCompleted {
    let chatId: string;
    try {
      chatId = this.chat.resetLearning(request.expectedChatId);
    } catch (error) {
      if (error instanceof ChatServiceError) {
        throw new DebugServiceError(error.detail.code, error.detail.message, 409);
      }
      throw error as Error;
    }
    const result: DebugResetCompleted = {
      requestId: request.requestId,
      status: 'completed',
      previousChatId: request.expectedChatId,
      chatId: chatId,
      completedAt: new Date().toISOString(),
    };
    this.receipts.set(request.requestId, copyReceipt(result));
    return result;
  }
  async reset(request: DebugResetRequest): Promise<DebugResetCompleted> {
    const previous = this.receipts.get(request.requestId);
    if (previous !== undefined) {
      if (previous.previousChatId !== request.expectedChatId) {
        throw new DebugServiceError('request_conflict', '请求身份不一致。', 409);
      }
      return copyReceipt(previous);
    }
    if (this.pendingReset !== null) {
      if (
        this.pendingReset.requestId !== request.requestId ||
        this.pendingReset.expectedChatId !== request.expectedChatId
      ) {
        throw new DebugServiceError('reset_in_progress', '正在处理原重置。', 409);
      }
      throw new DebugServiceError('reset_wait_timeout', '模拟收尾等待尚未完成。', 503, true);
    }
    if (this.holdNextReset) {
      this.holdNextReset = false;
      this.pendingReset = { requestId: request.requestId, expectedChatId: request.expectedChatId };
      throw new DebugServiceError('reset_wait_timeout', '模拟收尾等待尚未完成。', 503, true);
    }
    const result = this.complete(request);
    if (this.loseNextResetResponse) {
      this.loseNextResetResponse = false;
      throw new DebugServiceError('network_error', '模拟响应丢失，请核对回执。', 0, true);
    }
    return result;
  }
  completePendingReset(): void {
    const request = this.pendingReset;
    if (request !== null) {
      this.complete(request);
      this.pendingReset = null;
    }
  }
  async resetReceipt(requestId: string, expectedChatId: string): Promise<DebugResetReceipt> {
    const previous = this.receipts.get(requestId);
    if (previous !== undefined) {
      if (previous.previousChatId !== expectedChatId) {
        throw new DebugServiceError('request_conflict', '请求身份不一致。', 409);
      }
      return copyReceipt(previous);
    }
    if (this.pendingReset !== null && this.pendingReset.requestId === requestId) {
      if (this.pendingReset.expectedChatId !== expectedChatId) {
        throw new DebugServiceError('request_conflict', '请求身份不一致。', 409);
      }
      return {
        requestId: requestId,
        expectedChatId: expectedChatId,
        status: 'running',
        phase: 'stopping',
      };
    }
    throw new DebugServiceError('reset_receipt_not_found', '模拟服务没有该重置回执。', 404);
  }
}

function copyReceipt(receipt: DebugResetCompleted): DebugResetCompleted {
  return {
    requestId: receipt.requestId,
    status: 'completed',
    previousChatId: receipt.previousChatId,
    chatId: receipt.chatId,
    completedAt: receipt.completedAt,
  };
}
