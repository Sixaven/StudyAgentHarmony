import { describe, it, expect } from '@ohos/hypium';
import { ChatViewModel } from '../../../main/ets/chat/state/ChatViewModel';
import { FakeChatService } from '../../../main/ets/chat/demo/FakeChatService';
import { sampleMessage } from '../../../main/ets/chat/demo/ChatFixtures';
import { TaskSnapshot } from '../../../main/ets/chat/contracts/ChatTask';
import { ChatObserver, ChatSubscription } from '../../../main/ets/chat/contracts/ChatService';
import { createModel } from '../recovery/RecoverySupport';

class ObservedService extends FakeChatService {
  captured: ChatObserver[] = [];

  subscribe(taskId: string, observer: ChatObserver): ChatSubscription {
    this.captured.push(observer);
    return super.subscribe(taskId, observer);
  }
}

class DelayedStopService extends FakeChatService {
  private releaseGate: (() => void) | null = null;

  async stop(taskId: string, requestId: string, expectedChatId: string): Promise<TaskSnapshot> {
    await new Promise<void>((resolve) => {
      this.releaseGate = resolve;
    });
    return super.stop(taskId, requestId, expectedChatId);
  }

  releaseStop(): void {
    this.releaseGate?.();
  }
}

async function start(service: FakeChatService): Promise<ChatViewModel> {
  service.autoAdvance = false;
  const model = createModel(service);
  await model.load();
  model.setDraft('学习');
  await model.requestSend();
  return model;
}

export default function previewRecoveryTest() {
  describe('PreviewRecovery', () => {
    it('freezesDisconnectedTextAndReplacesItFromCurrentSnapshot', 0, async () => {
      const service = new FakeChatService('empty');
      const model = await start(service);
      service.publishPreview('draft-1', '第一段');
      service.failConnection();
      service.publishPreview('draft-1', '断线期间继续生成');
      expect(model.state.replyPreviews[0].text).assertEqual('第一段');
      expect(model.state.previewsFrozen).assertTrue();
      expect(model.state.canSend).assertFalse();
      await model.requestRetry();
      expect(model.state.replyPreviews[0].text).assertEqual('断线期间继续生成');
      expect(model.state.phase).assertEqual('processing');
      expect(service.sendCount).assertEqual(1);
      model.dispose();
    });

    it('reobservesAfterBackgroundAndIgnoresOldConnectionCallbacks', 0, async () => {
      const service = new ObservedService('empty');
      const model = await start(service);
      service.publishPreview('draft-1', '前台文字');
      const identity = model.state.task!;
      model.dispose();
      service.publishPreview('draft-1', '后台继续生成');
      await model.load();
      service.captured[0].onEvent({
        id: 'late',
        event: 'reply_preview',
        chatId: identity.chatId,
        taskId: identity.taskId,
        requestId: identity.requestId,
        taskRevision: identity.revision,
        streamRevision: 99,
        preview: { draftId: 'draft-1', order: 0, text: '旧连接文字', revision: 99 },
      });
      expect(model.state.replyPreviews[0].text).assertEqual('后台继续生成');
      expect(service.stopCount).assertEqual(0);
      model.dispose();
    });

    it('runningSnapshotsCannotUndoUnconfirmedStopFreeze', 0, async () => {
      const service = new DelayedStopService('empty');
      const model = await start(service);
      service.publishPreview('draft-1', '停止前文字');
      const stopping = model.requestStop();
      service.publishPreview('draft-1', 'POST 等待期间新文字');
      const current = model.state.task!;
      service.emit({
        id: 'discard-during-stop',
        event: 'reply_discarded',
        chatId: current.chatId,
        taskId: current.taskId,
        requestId: current.requestId,
        taskRevision: current.revision,
        streamRevision: 99,
        draftId: 'draft-1',
        reason: 'superseded',
      });
      model.applyTask(await service.getTask(model.state.task!.taskId));
      expect(model.state.phase).assertEqual('stopping');
      expect(model.state.replyPreviews[0].text).assertEqual('停止前文字');
      service.failConnection();
      model.applyTask(await service.getTask(model.state.task!.taskId));
      expect(model.state.phase).assertEqual('checking');
      expect(model.state.previewsFrozen).assertTrue();
      expect(model.state.replyPreviews[0].text).assertEqual('停止前文字');
      service.releaseStop();
      await stopping;
      service.advance();
      expect(model.state.replyPreviews.length).assertEqual(0);
      model.dispose();
    });

    it('restartTerminalKeepsSavedFactsAndClearsMemoryCounter', 0, async () => {
      const service = new FakeChatService('empty');
      const model = await start(service);
      service.publishPreview('restart-draft', '未保存文字');
      const terminal = await service.getTask(model.state.task!.taskId);
      terminal.status = 'failed';
      terminal.reason = 'server_restarted';
      terminal.revision++;
      terminal.streamRevision = 0;
      terminal.previews = [];
      terminal.savedMessages.push(sampleMessage('saved-before-restart', 11, '提交成功的正文'));
      terminal.canRetry = true;
      model.applyTask(terminal);
      expect(model.state.replyPreviews.length).assertEqual(0);
      expect(model.state.messages[1].content).assertEqual('提交成功的正文');
      expect(model.state.phase).assertEqual('failed');
      model.dispose();
    });

    it('failedTaskClearsPreviewAndRetryStartsNewIdentityWithoutNewUserMessage', 0, async () => {
      const service = new FakeChatService('empty');
      service.replyScenario = 'streaming_failure';
      const model = await start(service);
      service.advance();
      service.advance();
      const originalTask = model.state.task!.taskId;
      expect(model.state.replyPreviews.length).assertEqual(1);
      service.advance();
      expect(model.state.replyPreviews.length).assertEqual(0);
      expect(model.state.phase).assertEqual('failed');
      await model.requestRetry();
      expect(model.state.task!.taskId === originalTask).assertFalse();
      expect(model.state.messages.length).assertEqual(1);
      expect(service.sendCount).assertEqual(1);
      service.publishPreview('new-task-draft', '重试生成');
      expect(model.state.replyPreviews[0].text).assertEqual('重试生成');
      model.dispose();
    });
  });
}
