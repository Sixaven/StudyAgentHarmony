import { modelCallText } from '../../../main/ets/debug/content/DebugCopy';
import { describe, it, expect } from '@ohos/hypium';
import { EnvironmentViewModel } from '../../../main/ets/debug/features/environment/EnvironmentViewModel';
import { ExecutionViewModel } from '../../../main/ets/debug/features/execution/ExecutionViewModel';
import { LearningContextViewModel } from '../../../main/ets/debug/features/learning-context/LearningContextViewModel';
import { ModelCallViewModel } from '../../../main/ets/debug/features/learning-context/ModelCallViewModel';
import { FakeDebugService } from '../../../main/ets/debug/demo/FakeDebugService';
import { FakeChatService } from '../../../main/ets/chat/demo/FakeChatService';
import {
  DebugEnvironment,
  DebugLearningContext,
} from '../../../main/ets/debug/contracts/DebugData';
import {
  DebugTaskRead,
  DebugEventPage,
  DebugModelCallRead,
  DebugTaskSummary,
} from '../../../main/ets/debug/contracts/DebugExecution';
import { DebugServiceError } from '../../../main/ets/debug/contracts/DebugService';
import { emptyTask, fixtureTime, scriptCall } from '../../../main/ets/debug/demo/DebugFixtures';
import { ChatConfiguration } from '../../../main/ets/chat/bootstrap/ChatConfig';

const config: ChatConfiguration = {
  mode: 'fake',
  baseUrl: '',
  requestTimeoutMs: 15000,
  streamIdleTimeoutMs: 90000,
};
class ReadService extends FakeDebugService {
  failEnvironment: boolean = false;
  deferred: boolean = false;
  incompatible: boolean = false;
  resolvers: ((value: DebugEnvironment) => void)[] = [];
  currentTask: string = 'task-a';
  missingTask: string | null = null;
  instance: string = 'instance-a';
  afters: number[] = [];
  taskRequests: string[] = [];
  constructor() {
    super(new FakeChatService('empty'));
  }
  async environment(): Promise<DebugEnvironment> {
    if (this.incompatible) {
      throw new DebugServiceError('protocol_error', '协议不兼容');
    }
    if (this.failEnvironment) {
      throw new DebugServiceError('debug_disabled', '调试关闭', 404);
    }
    if (this.deferred) {
      return new Promise<DebugEnvironment>((resolve) => {
        this.resolvers.push(resolve);
      });
    }
    return super.environment();
  }
  async latestTask(): Promise<DebugTaskRead> {
    return this.task(this.currentTask);
  }
  async task(id: string): Promise<DebugTaskRead> {
    this.taskRequests.push(id);
    if (id === this.missingTask) {
      throw new DebugServiceError('not_found', '任务不存在', 404);
    }
    const result = emptyTask('chat');
    const summary: DebugTaskSummary = {
      chatId: 'chat',
      taskId: id,
      requestId: 'request',
      parentTaskId: null,
      runtimeTaskId: null,
      revision: 1,
      status: 'failed',
      outcome: null,
      reason: '失败',
      runtimeReason: null,
      error: { code: 'model_error', message: '模拟失败' },
      canRetry: true,
      createdAt: fixtureTime,
      updatedAt: fixtureTime,
    };
    result.task = summary;
    result.traceAvailability = 'available';
    result.traceUnavailableReason = null;
    result.serverInstanceId = this.instance;
    return result;
  }
  async events(id: string, after: number = 0, limit: number = 50): Promise<DebugEventPage> {
    this.afters.push(after);
    return {
      chatId: 'chat',
      taskId: id,
      serverInstanceId: this.instance,
      checkedAt: fixtureTime,
      traceAvailability: 'available',
      traceUnavailableReason: null,
      firstAvailableEventId: 1,
      droppedEventCount: 0,
      truncated: false,
      events: [
        {
          eventId: after + 1,
          taskId: id,
          occurredAt: fixtureTime,
          runtimeTaskId: null,
          stage: 'learning',
          kind: 'task_finished',
          round: null,
          callId: null,
          summary: '失败任务仍能读取',
          elapsedMs: null,
          tool: null,
        },
      ],
      nextAfter: after + 1,
      hasMore: true,
    };
  }
  async learningContext(): Promise<DebugLearningContext> {
    return {
      chatId: 'chat',
      checkedAt: fixtureTime,
      scope: null,
      stateVersion: null,
      learning: null,
    };
  }
  async modelCall(taskId: string, callId: string): Promise<DebugModelCallRead> {
    const result = scriptCall('chat', true);
    result.taskId = taskId;
    result.call.callId = callId;
    return result;
  }
}
export default function debugReadFlowTest() {
  describe('DebugReadFlow', () => {
    it('disablesPreviouslyCompatibleEnvironmentWhileRechecking', 0, async () => {
      const service = new ReadService();
      let allowed = false;
      const model = new EnvironmentViewModel(service, config, (data) => {
        allowed = data !== null;
      });
      await model.refresh();
      expect(allowed).assertTrue();
      service.deferred = true;
      const pending = model.refresh();
      expect(model.state.loading).assertTrue();
      expect(model.state.compatible).assertFalse();
      expect(allowed).assertFalse();
      service.resolvers[0](await new FakeDebugService(new FakeChatService('empty')).environment());
      await pending;
      expect(model.state.compatible).assertTrue();
      expect(allowed).assertTrue();
    });
    it('allowsRetryAfterFailedEnvironmentCheck', 0, async () => {
      const service = new ReadService();
      service.failEnvironment = true;
      const model = new EnvironmentViewModel(service, config);
      await model.refresh();
      expect(model.state.compatible).assertFalse();
      expect(model.state.notice.length > 0).assertTrue();
      service.failEnvironment = false;
      await model.refresh();
      expect(model.state.compatible).assertTrue();
      expect(model.state.notice).assertEqual('');
    });
    it('explainsIncompatibleProtocolAndDisablesCapabilities', 0, async () => {
      const service = new ReadService();
      service.incompatible = true;
      let allowed = false;
      const model = new EnvironmentViewModel(service, config, (data) => {
        allowed = data !== null;
      });
      await model.refresh();
      expect(model.state.compatible).assertFalse();
      expect(allowed).assertFalse();
      expect(model.state.notice.includes('协议')).assertTrue();
    });
    it('keepsTimedEnvironmentSnapshotOnFailure', 0, async () => {
      const service = new ReadService();
      const model = new EnvironmentViewModel(service, config);
      await model.refresh();
      const previous = model.state.data;
      service.failEnvironment = true;
      await model.refresh();
      expect(model.state.data).assertEqual(previous);
      expect(model.state.stale).assertTrue();
      expect(model.state.notice.includes('debug_disabled')).assertTrue();
      expect(model.state.compatible).assertFalse();
    });
    it('discardsLateEnvironmentAfterExit', 0, async () => {
      const service = new ReadService();
      service.deferred = true;
      const model = new EnvironmentViewModel(service, config);
      const pending = model.refresh();
      model.invalidate();
      service.resolvers[0](await new FakeDebugService(new FakeChatService('empty')).environment());
      await pending;
      expect(model.state.data).assertEqual(null);
      expect(model.state.loading).assertFalse();
    });
    it('newestRefreshWinsOverOlderResponse', 0, async () => {
      const service = new ReadService();
      service.deferred = true;
      const model = new EnvironmentViewModel(service, config);
      const first = model.refresh();
      const second = model.refresh();
      const environment = await new FakeDebugService(new FakeChatService('empty')).environment();
      environment.model = 'newer';
      service.resolvers[1](environment);
      await second;
      const old = await new FakeDebugService(new FakeChatService('empty')).environment();
      old.model = 'older';
      service.resolvers[0](old);
      await first;
      expect(model.state.data?.model).assertEqual('newer');
    });
    it('refreshesFixedFailedTaskAndRestartsCachePaging', 0, async () => {
      const service = new ReadService();
      const model = new ExecutionViewModel(service);
      await model.open();
      service.currentTask = 'task-b';
      await model.refresh();
      expect(model.state.read?.task?.taskId).assertEqual('task-a');
      expect(model.state.read?.task?.status).assertEqual('failed');
      await model.loadMore();
      expect(service.afters[service.afters.length - 1]).assertEqual(1);
      service.instance = 'instance-b';
      await model.refresh();
      expect(service.afters[service.afters.length - 1]).assertEqual(0);
      expect(model.state.events.length).assertEqual(1);
    });

    it('reloadsFirstPageWhenProcessChangesDuringPaging', 0, async () => {
      const service = new ReadService();
      const model = new ExecutionViewModel(service);
      await model.open();
      service.instance = 'instance-b';
      await model.loadMore();
      expect(model.state.read?.serverInstanceId).assertEqual('instance-b');
      expect(service.afters[service.afters.length - 1]).assertEqual(0);
      expect(model.state.events.length).assertEqual(1);
    });

    it('rejectsForeignLearningIdentityAndSeparatesSnapshot', 0, async () => {
      const service = new ReadService();
      const facts = new LearningContextViewModel(service, () => 'other-chat');
      await facts.refresh();
      expect(facts.state.data).assertEqual(null);
      expect(facts.state.notice.includes('protocol_error')).assertTrue();
      const calls = new ModelCallViewModel(service);
      await calls.select('task-a', 'call-a');
      expect(calls.state.read?.usage).assertEqual(null);
      expect(calls.state.read?.preview?.truncated).assertTrue();
      expect(facts.state.data).assertEqual(null);
      calls.clear();
      expect(calls.state.read).assertEqual(null);
    });

    it('clearsMissingTaskAndReadsCurrentLatest', 0, async () => {
      const service = new ReadService();
      const model = new ExecutionViewModel(service);
      await model.open();
      service.missingTask = 'task-a';
      service.currentTask = 'task-b';
      await model.refresh();
      expect(model.state.read?.task?.taskId).assertEqual('task-b');
      expect(model.state.events[0].taskId).assertEqual('task-b');
    });
    it('copiesUnknownUsageWithoutInventingTokens', 0, () => {
      const read = scriptCall('chat', true);
      const copy = modelCallText(read);
      expect(copy.includes('实际 usage: 未返回')).assertTrue();
      expect(copy.includes('totalTokens: 0')).assertFalse();
      expect(copy.includes('script_context')).assertTrue();
      expect(copy.includes('截断: true')).assertTrue();
    });

    it('representsNoCurrentSessionWithoutInventingFacts', 0, async () => {
      const model = new LearningContextViewModel(new ReadService());
      await model.refresh();
      expect(model.state.data?.learning).assertEqual(null);
      expect(model.state.notice).assertEqual('');
    });
  });
}
