import { describe, it, expect } from '@ohos/hypium';
import { DebugApi } from '../../../main/ets/debug/transport/DebugApi';
import { DebugServiceError } from '../../../main/ets/debug/contracts/DebugService';
import { ProtocolTransport } from '../../chat/transport/ProtocolTransport';

function environment(): string {
  return '{"data":{"protocolVersion":"0.4","debugProtocolVersion":"1.0","serverInstanceId":"instance","checkedAt":"2026-10-05T00:00:00.000Z","serviceMode":"script","engine":"manual","model":"script","debugEnabled":true,"capabilities":{"environment":true,"execution":true,"learningContext":true,"resetLearning":true}}}';
}

async function code(action: () => Promise<Object>): Promise<string> {
  try {
    await action();
    return 'none';
  } catch (error) {
    if (error instanceof DebugServiceError) {
      return error.code;
    }
    return 'unexpected';
  }
}

export default function debugApiTest() {
  describe('DebugApi', () => {
    it('rejectsAvailableTraceWithNoTaskReasonWithoutStartingWrites', 0, async () => {
      const transport = new ProtocolTransport();
      transport.reply = {
        status: 200,
        body: '{"data":{"traceAvailability":"available","traceUnavailableReason":"no_task","firstAvailableEventId":1,"droppedEventCount":0,"truncated":false}}',
      };
      expect(await code(() => new DebugApi(transport).latestTask())).assertEqual('protocol_error');
      expect(transport.methods.length).assertEqual(1);
      expect(transport.methods[0]).assertEqual('GET');
    });
    it('loadsActualEnvironmentWithoutCallingModel', 0, async () => {
      const transport = new ProtocolTransport();
      transport.reply = { status: 200, body: environment() };
      const result = await new DebugApi(transport).environment();
      expect(result.serviceMode).assertEqual('script');
      expect(transport.paths[0]).assertEqual('/debug/environment');
      expect(transport.methods.length).assertEqual(1);
      expect(transport.methods[0]).assertEqual('GET');
    });
    it('rejectsMissingVersionAndNeverFallsBack', 0, async () => {
      const transport = new ProtocolTransport();
      transport.reply = {
        status: 200,
        body: environment().replace('"debugProtocolVersion":"1.0",', ''),
      };
      expect(await code(() => new DebugApi(transport).environment())).assertEqual('protocol_error');
      expect(transport.methods.length).assertEqual(1);
    });
    it('preservesDisabledAndReceiptNotFoundSeparately', 0, async () => {
      const transport = new ProtocolTransport();
      const api = new DebugApi(transport);
      transport.reply = {
        status: 404,
        body: '{"error":{"code":"debug_disabled","message":"关闭"}}',
      };
      expect(await code(() => api.environment())).assertEqual('debug_disabled');
      transport.reply = {
        status: 404,
        body: '{"error":{"code":"reset_receipt_not_found","message":"无回执"}}',
      };
      expect(await code(() => api.resetReceipt('reset', 'old'))).assertEqual(
        'reset_receipt_not_found',
      );
    });
    it('acceptsOnlyIdentityMatchedRunningReceipt', 0, async () => {
      const transport = new ProtocolTransport();
      transport.reply = {
        status: 202,
        body: '{"data":{"requestId":"reset","expectedChatId":"old","status":"running","phase":"stopping"}}',
      };
      const api = new DebugApi(transport);
      expect((await api.resetReceipt('reset', 'old')).status).assertEqual('running');
      expect(await code(() => api.resetReceipt('reset', 'other'))).assertEqual('protocol_error');
    });
    it('doesNotReplayTimedOutReset', 0, async () => {
      const transport = new ProtocolTransport();
      transport.reply = {
        status: 503,
        body: '{"error":{"code":"reset_wait_timeout","message":"核对"}}',
      };
      const api = new DebugApi(transport);
      expect(
        await code(() => api.reset({ requestId: 'reset', expectedChatId: 'old' })),
      ).assertEqual('reset_wait_timeout');
      expect(transport.methods.length).assertEqual(1);
      expect(transport.bodies[0]).assertEqual('{"requestId":"reset","expectedChatId":"old"}');
    });

    it('rejectsUnsupportedVersionAndUnknownEnvironmentEnum', 0, async () => {
      const transport = new ProtocolTransport();
      const api = new DebugApi(transport);
      transport.reply = { status: 200, body: environment().replace('"1.0"', '"9.0"') };
      expect(await code(() => api.environment())).assertEqual('protocol_error');
      transport.reply = { status: 200, body: environment().replace('"manual"', '"other"') };
      expect(await code(() => api.environment())).assertEqual('protocol_error');
    });
    it('preservesEventGapsButRejectsWrongScopeAndOrder', 0, async () => {
      const transport = new ProtocolTransport();
      const api = new DebugApi(transport);
      transport.reply = { status: 200, body: gapPage() };
      const page = await api.events('task', 0);
      expect(page.events[0].eventId).assertEqual(3);
      expect(page.droppedEventCount).assertEqual(2);
      transport.reply = {
        status: 200,
        body: gapPage().replace('"taskId":"task"', '"taskId":"other"'),
      };
      expect(await code(() => api.events('task'))).assertEqual('protocol_error');
      transport.reply = { status: 200, body: gapPage().replace('"nextAfter":3', '"nextAfter":2') };
      expect(await code(() => api.events('task'))).assertEqual('protocol_error');
      expect(transport.methods.every((method: string) => method === 'GET')).assertTrue();
    });
    it('acceptsEmptyToolOutputAsKnownText', 0, async () => {
      const transport = new ProtocolTransport();
      transport.reply = {
        status: 200,
        body: gapPage()
          .replace('"kind":"task_finished"', '"kind":"tool_finished"')
          .replace(
            '"tool":null',
            '"tool":{"name":"query","inputSummary":"","validation":"valid","resultStatus":"succeeded","outputSummary":"","evidence":[],"truncated":false}',
          ),
      };
      const page = await new DebugApi(transport).events('task');
      expect(page.events[0].tool?.outputSummary).assertEqual('');
    });
    it('encodesIdentifiersAndChecksLearningIdentity', 0, async () => {
      const transport = new ProtocolTransport();
      transport.reply = { status: 404, body: '{"error":{"code":"not_found","message":"不存在"}}' };
      const api = new DebugApi(transport);
      expect(await code(() => api.task('task/a?b'))).assertEqual('not_found');
      expect(transport.paths[0]).assertEqual('/debug/tasks/task%2Fa%3Fb');
      transport.reply = {
        status: 200,
        body: '{"data":{"chatId":"chat","checkedAt":"2026-10-05T00:00:00.000Z","scope":null,"stateVersion":1,"learning":null}}',
      };
      expect(await code(() => api.learningContext())).assertEqual('protocol_error');
    });

    it('rejectsWrongCompletedReceiptIdentity', 0, async () => {
      const transport = new ProtocolTransport();
      transport.reply = {
        status: 200,
        body: '{"data":{"requestId":"other","previousChatId":"old","chatId":"new","status":"completed","completedAt":"2026-10-05T00:00:00.000Z"}}',
      };
      expect(
        await code(() =>
          new DebugApi(transport).reset({ requestId: 'reset', expectedChatId: 'old' }),
        ),
      ).assertEqual('protocol_error');
    });
  });
}

function gapPage(): string {
  return '{"data":{"chatId":"chat","taskId":"task","serverInstanceId":"server","checkedAt":"2026-10-05T00:00:00.000Z","traceAvailability":"available","traceUnavailableReason":null,"firstAvailableEventId":3,"droppedEventCount":2,"truncated":true,"events":[{"eventId":3,"occurredAt":"2026-10-05T00:00:00.000Z","taskId":"task","runtimeTaskId":null,"stage":"learning","kind":"task_finished","round":null,"callId":null,"summary":"完成","elapsedMs":0,"tool":null}],"nextAfter":3,"hasMore":false}}';
}
