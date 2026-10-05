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
  async reset(request: DebugResetRequest): Promise<DebugResetCompleted> {
    throw new DebugServiceError('not_implemented', '模拟重置尚未接入。');
  }
  async resetReceipt(requestId: string, expectedChatId: string): Promise<DebugResetReceipt> {
    throw new DebugServiceError('not_implemented', '模拟重置尚未接入。');
  }
}
