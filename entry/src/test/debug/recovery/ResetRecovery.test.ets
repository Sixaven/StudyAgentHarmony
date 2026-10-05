import {
  AcceptedMessage,
  SendRequest,
  ChatObserver,
  ChatSubscription,
} from '../../../main/ets/chat/contracts/ChatService';
import { ResetController } from '../../../main/ets/debug/features/reset/ResetController';
import { MemoryResetJournal } from '../../../main/ets/debug/recovery/ResetJournal';
import { sampleTask } from '../../../main/ets/chat/demo/ChatFixtures';
import { describe, it, expect } from '@ohos/hypium';
import { FakeChatService } from '../../../main/ets/chat/demo/FakeChatService';
import { FakeDebugService } from '../../../main/ets/debug/demo/FakeDebugService';
import { ChatViewModel } from '../../../main/ets/chat/state/ChatViewModel';
import { MemoryPendingRequestStore } from '../../../main/ets/chat/recovery/PendingRequestStore';

class DeferredSendService extends FakeChatService {
  accepted: AcceptedMessage | null = null;
  private resolveSend: ((value: AcceptedMessage) => void) | null = null;
  async send(request: SendRequest): Promise<AcceptedMessage> {
    this.accepted = await super.send(request);
    return new Promise<AcceptedMessage>((resolve) => {
      this.resolveSend = resolve;
    });
  }
  release(): void {
    if (this.accepted !== null && this.resolveSend !== null) {
      this.resolveSend(this.accepted);
    }
  }
}
class RetainedObserverService extends FakeChatService {
  retained: ChatObserver | null = null;
  subscribe(taskId: string, observer: ChatObserver): ChatSubscription {
    this.retained = observer;
    return { dispose: () => {} };
  }
}
export default function resetRecoveryTest() {
  describe('DebugResetRecovery', () => {
    it('lateAcceptedHttpCannotRestoreOldChatAfterReset', 0, async () => {
      const fake = new DeferredSendService('empty');
      fake.autoAdvance = false;
      const pending = new MemoryPendingRequestStore();
      const chat = new ChatViewModel(fake, pending);
      await chat.load();
      chat.setDraft('旧发送');
      const sending = chat.requestSend();
      await new Promise<void>((resolve) => setTimeout(resolve, 0));
      expect(fake.accepted !== null).assertTrue();
      const reset = new ResetController(
        new FakeDebugService(fake),
        chat,
        new MemoryResetJournal(),
        'fake',
        () => 'reset-http',
      );
      await reset.confirm();
      const current = chat.state.chatId;
      chat.setDraft('新草稿');
      fake.release();
      await sending;
      expect(chat.state.chatId).assertEqual(current);
      expect(chat.state.chatId === 'demo-chat').assertFalse();
      expect(chat.state.messages.length).assertEqual(0);
      expect(chat.state.task).assertEqual(null);
      expect(chat.state.draft).assertEqual('新草稿');
      expect(pending.read()).assertEqual(null);
      expect(chat.state.canSend).assertTrue();
      reset.dispose();
      chat.dispose();
    });
    it('oldCompletedReplayNeverDeletesNewMessages', 0, async () => {
      const fake = new FakeChatService('empty');
      fake.autoAdvance = false;
      const service = new FakeDebugService(fake);
      const receipt = await service.reset({ requestId: 'reset-a', expectedChatId: 'demo-chat' });
      await fake.send({ requestId: 'new-send', expectedChatId: receipt.chatId, text: '新聊天' });
      await service.reset({ requestId: 'reset-a', expectedChatId: 'demo-chat' });
      expect((await fake.loadChat()).messages.length).assertEqual(1);
    });
    it('oldPendingCannotBeReboundToNewChat', 0, async () => {
      const fake = new FakeChatService('empty');
      fake.autoAdvance = false;
      await new FakeDebugService(fake).reset({ requestId: 'reset-a', expectedChatId: 'demo-chat' });
      const store = new MemoryPendingRequestStore();
      store.save({
        kind: 'send',
        requestId: 'old-send',
        expectedChatId: 'demo-chat',
        text: '旧消息',
        taskId: '',
      });
      const chat = new ChatViewModel(fake, store);
      await chat.load();
      await chat.requestRetry();
      expect(fake.sendCount).assertEqual(0);
      expect(chat.state.pending.length).assertEqual(0);
      expect(store.read()).assertEqual(null);
      expect(chat.state.chatId === 'demo-chat').assertFalse();
      chat.dispose();
    });

    it('resetBarrierDisablesEveryWriteControl', 0, async () => {
      const fake = new FakeChatService('empty');
      const chat = new ChatViewModel(fake);
      await chat.load();
      chat.state.phase = 'failed';
      chat.state.task = sampleTask('failed');
      chat.beginReset();
      expect(chat.state.canRetryTask).assertFalse();
      expect(chat.state.canRetry).assertFalse();
      expect(chat.state.canStop).assertFalse();
      expect(chat.state.canSend).assertFalse();
    });
    it('lateOldSubscriptionCannotRestoreMessagesOrTask', 0, async () => {
      const fake = new RetainedObserverService('empty');
      fake.autoAdvance = false;
      const chat = new ChatViewModel(fake);
      await chat.load();
      chat.setDraft('旧问题');
      await chat.requestSend();
      const old = chat.state.task;
      const observer = fake.retained;
      if (old === null || observer === null) {
        throw new Error('未建立旧任务观察。');
      }
      const reset = new ResetController(
        new FakeDebugService(fake),
        chat,
        new MemoryResetJournal(),
        'fake',
        () => 'reset-a',
      );
      await reset.confirm();
      chat.setDraft('新草稿');
      observer.onEvent({
        id: 'late',
        event: 'task_snapshot',
        chatId: old.chatId,
        taskId: old.taskId,
        requestId: old.requestId,
        task: old,
      });
      expect(chat.state.messages.length).assertEqual(0);
      expect(chat.state.task).assertEqual(null);
      expect(chat.state.draft).assertEqual('新草稿');
      chat.dispose();
    });
    it('legacyAcceptedPendingOnlyReconcilesSavedResult', 0, async () => {
      const fake = new FakeChatService('empty');
      fake.autoAdvance = false;
      await fake.send({ requestId: 'legacy', expectedChatId: 'demo-chat', text: '已接受' });
      const store = new MemoryPendingRequestStore({
        kind: 'send',
        requestId: 'legacy',
        expectedChatId: null,
        text: '已接受',
        taskId: '',
      });
      const chat = new ChatViewModel(fake, store);
      await chat.load();
      expect(store.read()).assertEqual(null);
      expect(fake.sendCount).assertEqual(1);
      expect(chat.state.messages[0].content).assertEqual('已接受');
      chat.dispose();
    });

    it('legacyUnacceptedPendingCannotAcquireCurrentIdentity', 0, async () => {
      const fake = new FakeChatService('empty');
      const store = new MemoryPendingRequestStore({
        kind: 'send',
        requestId: 'legacy',
        expectedChatId: null,
        text: '旧版消息',
        taskId: '',
      });
      const chat = new ChatViewModel(fake, store);
      await chat.load();
      await chat.requestRetry();
      expect(fake.sendCount).assertEqual(0);
      expect(chat.state.notice.includes('身份')).assertTrue();
      expect(chat.state.hasUnconfirmed).assertTrue();
      chat.dispose();
    });
  });
}
