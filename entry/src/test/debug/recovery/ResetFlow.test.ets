import { describe, it, expect } from '@ohos/hypium';
import { ResetController } from '../../../main/ets/debug/features/reset/ResetController';
import { MemoryResetJournal, ResetIntent } from '../../../main/ets/debug/recovery/ResetJournal';
import { FakeDebugService } from '../../../main/ets/debug/demo/FakeDebugService';
import { FakeChatService } from '../../../main/ets/chat/demo/FakeChatService';
import { ChatViewModel } from '../../../main/ets/chat/state/ChatViewModel';
import { MemoryPendingRequestStore } from '../../../main/ets/chat/recovery/PendingRequestStore';
import {
  DebugResetRequest,
  DebugResetCompleted,
  DebugResetReceipt,
} from '../../../main/ets/debug/contracts/DebugData';
import { DebugServiceError } from '../../../main/ets/debug/contracts/DebugService';
class FailingJournal extends MemoryResetJournal {
  failSave: boolean = false;
  failClear: boolean = false;
  save(intent: ResetIntent): void {
    if (this.failSave) {
      throw new Error('保存失败');
    }
    super.save(intent);
  }
  clear(): void {
    if (this.failClear) {
      throw new Error('清理失败');
    }
    super.clear();
  }
}
class ControlledResetService extends FakeDebugService {
  posts: DebugResetRequest[] = [];
  lookups: number = 0;
  lookupError: string | null = null;
  loseResponse: boolean = false;
  running: boolean = false;
  wrongReceipt: boolean = false;
  async reset(request: DebugResetRequest): Promise<DebugResetCompleted> {
    this.posts.push(request);
    const result = await super.reset(request);
    if (this.loseResponse) {
      this.loseResponse = false;
      throw new DebugServiceError('network_error', '响应丢失', 0, true);
    }
    if (this.wrongReceipt) {
      result.requestId = 'other-reset';
    }
    return result;
  }
  async resetReceipt(id: string, chatId: string): Promise<DebugResetReceipt> {
    this.lookups++;
    if (this.lookupError !== null) {
      throw new DebugServiceError(this.lookupError, '核对失败', 404);
    }
    if (this.running) {
      return { requestId: id, expectedChatId: chatId, status: 'running', phase: 'stopping' };
    }
    return super.resetReceipt(id, chatId);
  }
}
export default function resetFlowTest() {
  describe('DebugResetFlow', () => {
    it('disposedRecoveryNeverStartsReadsOrChangesChat', 0, async () => {
      const fake = new FakeChatService('empty');
      const chat = new ChatViewModel(fake);
      await chat.load();
      const service = new ControlledResetService(fake);
      const journal = new MemoryResetJournal();
      journal.save({ endpoint: 'fake', requestId: 'reset-a', expectedChatId: 'demo-chat' });
      const reset = new ResetController(service, chat, journal, 'fake');
      reset.dispose();
      expect(await reset.recover()).assertFalse();
      expect(service.lookups).assertEqual(0);
      expect(service.posts.length).assertEqual(0);
      expect(chat.state.resetBarrier).assertFalse();
      expect(journal.read()?.requestId).assertEqual('reset-a');
    });
    it('backgroundAndRepeatedForegroundKeepReceiptChecksSerial', 0, async () => {
      const fake = new FakeChatService('empty');
      const chat = new ChatViewModel(fake);
      await chat.load();
      const service = new ControlledResetService(fake);
      service.running = true;
      const journal = new MemoryResetJournal();
      journal.save({ endpoint: 'fake', requestId: 'reset-a', expectedChatId: 'demo-chat' });
      const reset = new ResetController(service, chat, journal, 'fake');
      await reset.recover();
      reset.setVisible(true);
      reset.setForeground(true);
      reset.setForeground(true);
      await reset.reconcile();
      reset.setForeground(false);
      await new Promise<void>((resolve) => setTimeout(resolve, 1200));
      expect(service.lookups).assertEqual(2);
      expect(service.posts.length).assertEqual(0);
      expect(chat.state.resetBarrier).assertTrue();
      reset.dispose();
    });
    it('cancelledConfirmationMakesNoBackendOrJournalChange', 0, async () => {
      const fake = new FakeChatService('ready');
      const chat = new ChatViewModel(fake);
      await chat.load();
      const service = new ControlledResetService(fake);
      const journal = new MemoryResetJournal();
      const reset = new ResetController(service, chat, journal, 'fake');
      chat.setDraft('取消后保留草稿');
      reset.offerConfirmation();
      expect(reset.state.confirmationVisible).assertTrue();
      reset.cancelConfirmation();
      expect(reset.state.confirmationVisible).assertFalse();
      expect(chat.state.draft).assertEqual('取消后保留草稿');
      expect(chat.state.resetBarrier).assertFalse();
      expect(service.posts.length).assertEqual(0);
      expect(journal.read()).assertEqual(null);
      expect(chat.state.messages.length > 0).assertTrue();
    });
    it('doesNotPostWhenJournalCannotBeSaved', 0, async () => {
      const fake = new FakeChatService('empty');
      const chat = new ChatViewModel(fake);
      await chat.load();
      const service = new ControlledResetService(fake);
      const journal = new FailingJournal();
      journal.failSave = true;
      const reset = new ResetController(service, chat, journal, 'fake', () => 'reset-a');
      await reset.confirm();
      expect(service.posts.length).assertEqual(0);
      expect(journal.read()).assertEqual(null);
      expect(chat.state.resetBarrier).assertFalse();
    });
    it('clearsSharedFakeAndUIOnlyAfterBackendReceipt', 0, async () => {
      const fake = new FakeChatService('ready');
      fake.autoAdvance = false;
      const pending = new MemoryPendingRequestStore();
      const chat = new ChatViewModel(fake, pending);
      await chat.load();
      chat.setDraft('未发送');
      const old = chat.state.chatId;
      const service = new ControlledResetService(fake);
      const journal = new MemoryResetJournal();
      const reset = new ResetController(service, chat, journal, 'fake', () => 'reset-a');
      await reset.confirm();
      expect(chat.state.chatId === old).assertFalse();
      expect(chat.state.messages.length).assertEqual(0);
      expect(chat.state.draft).assertEqual('');
      expect(chat.state.replyPreviews.length).assertEqual(0);
      expect(chat.state.resetBarrier).assertFalse();
      expect(journal.read()).assertEqual(null);
      expect((await fake.loadChat()).messages.length).assertEqual(0);
    });
    it('keepsOriginalIntentAfterLostResponseAndReconcilesWithoutPosting', 0, async () => {
      const fake = new FakeChatService('empty');
      const chat = new ChatViewModel(fake);
      await chat.load();
      const service = new ControlledResetService(fake);
      service.loseResponse = true;
      const journal = new MemoryResetJournal();
      const reset = new ResetController(service, chat, journal, 'fake', () => 'reset-a');
      await reset.confirm();
      expect(journal.read()?.requestId).assertEqual('reset-a');
      expect(chat.state.resetBarrier).assertTrue();
      await reset.reconcile();
      expect(service.posts.length).assertEqual(1);
      expect(journal.read()).assertEqual(null);
      expect(chat.state.resetBarrier).assertFalse();
    });
    it('preservesDisabled404AndRunningRatherThanReposting', 0, async () => {
      const fake = new FakeChatService('empty');
      const chat = new ChatViewModel(fake);
      await chat.load();
      const service = new ControlledResetService(fake);
      const journal = new MemoryResetJournal();
      journal.save({ endpoint: 'fake', requestId: 'reset-a', expectedChatId: 'demo-chat' });
      const reset = new ResetController(service, chat, journal, 'fake');
      service.lookupError = 'debug_disabled';
      await reset.recover();
      expect(service.posts.length).assertEqual(0);
      expect(journal.read()?.requestId).assertEqual('reset-a');
      service.lookupError = null;
      service.running = true;
      await reset.reconcile();
      expect(reset.state.phase).assertEqual('running');
      expect(service.posts.length).assertEqual(0);
      expect(chat.state.resetBarrier).assertTrue();
    });
    it('continuesMissingReceiptWithSameIdAndNeverDeletesAgainAfterLocalFailure', 0, async () => {
      const fake = new FakeChatService('empty');
      const chat = new ChatViewModel(fake);
      await chat.load();
      const service = new ControlledResetService(fake);
      const journal = new FailingJournal();
      journal.save({ endpoint: 'fake', requestId: 'reset-a', expectedChatId: 'demo-chat' });
      journal.failClear = true;
      const reset = new ResetController(service, chat, journal, 'fake');
      await reset.recover();
      expect(service.posts[0].requestId).assertEqual('reset-a');
      expect(service.posts[0].expectedChatId).assertEqual('demo-chat');
      expect(reset.state.phase).assertEqual('local_cleanup');
      expect(chat.state.resetBarrier).assertTrue();
      journal.failClear = false;
      await reset.reconcile();
      expect(service.posts.length).assertEqual(1);
      expect(journal.read()).assertEqual(null);
      expect(chat.state.resetBarrier).assertFalse();
    });

    it('neverOverwritesAnExistingJournalWithANewResetId', 0, async () => {
      const fake = new FakeChatService('empty');
      const chat = new ChatViewModel(fake);
      await chat.load();
      const service = new ControlledResetService(fake);
      service.lookupError = 'debug_disabled';
      const journal = new MemoryResetJournal();
      journal.save({ endpoint: 'fake', requestId: 'original-reset', expectedChatId: 'demo-chat' });
      const reset = new ResetController(service, chat, journal, 'fake', () => 'new-reset');
      await reset.confirm();
      expect(service.posts.length).assertEqual(0);
      expect(journal.read()?.requestId).assertEqual('original-reset');
      expect(chat.state.resetBarrier).assertTrue();
    });
    it('wrongReceiptRemainsUnconfirmedWithoutLocalCleanup', 0, async () => {
      const fake = new FakeChatService('ready');
      const chat = new ChatViewModel(fake);
      await chat.load();
      const service = new ControlledResetService(fake);
      service.wrongReceipt = true;
      const journal = new MemoryResetJournal();
      const reset = new ResetController(service, chat, journal, 'fake', () => 'reset-a');
      await reset.confirm();
      expect(chat.state.messages.length > 0).assertTrue();
      expect(chat.state.resetBarrier).assertTrue();
      expect(journal.read()?.requestId).assertEqual('reset-a');
      expect(reset.state.phase).assertEqual('unconfirmed');
      service.wrongReceipt = false;
      await reset.reconcile();
      expect(service.posts.length).assertEqual(1);
      expect(journal.read()).assertEqual(null);
    });
    it('staleIntentLoadsNewFactsWithoutDeletingThem', 0, async () => {
      const fake = new FakeChatService('empty');
      fake.autoAdvance = false;
      const service = new ControlledResetService(fake);
      const current = await service.reset({
        requestId: 'other-reset',
        expectedChatId: 'demo-chat',
      });
      await fake.send({
        requestId: 'new-send',
        expectedChatId: current.chatId,
        text: '后来合法的新消息',
      });
      service.posts = [];
      const journal = new MemoryResetJournal();
      journal.save({ endpoint: 'fake', requestId: 'old-reset', expectedChatId: 'demo-chat' });
      const chat = new ChatViewModel(fake);
      const reset = new ResetController(service, chat, journal, 'fake');
      await reset.recover();
      expect(service.posts.length).assertEqual(1);
      expect(chat.state.messages[0].content).assertEqual('后来合法的新消息');
      expect(journal.read()).assertEqual(null);
      expect(chat.state.resetBarrier).assertFalse();
      chat.dispose();
    });

    it('doesNotSendOldIntentToNewEndpoint', 0, async () => {
      const fake = new FakeChatService('empty');
      const chat = new ChatViewModel(fake);
      const service = new ControlledResetService(fake);
      const journal = new MemoryResetJournal();
      journal.save({ endpoint: 'old-server', requestId: 'reset-a', expectedChatId: 'demo-chat' });
      const reset = new ResetController(service, chat, journal, 'new-server');
      await reset.recover();
      expect(service.lookups).assertEqual(0);
      expect(service.posts.length).assertEqual(0);
      expect(chat.state.resetBarrier).assertTrue();
      expect(journal.read()?.endpoint).assertEqual('old-server');
    });
  });
}
