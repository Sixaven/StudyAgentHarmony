import { describe, it, expect } from '@ohos/hypium';
import { ChatViewModel } from '../../../main/ets/chat/state/ChatViewModel';
import { FakeChatService } from '../../../main/ets/chat/demo/FakeChatService';
import { sampleTask, sampleMessage } from '../../../main/ets/chat/demo/ChatFixtures';
import { copyTask } from '../../../main/ets/chat/demo/FakeReplies';
import { createModel } from '../recovery/RecoverySupport';

async function start(service: FakeChatService): Promise<ChatViewModel> {
  service.autoAdvance = false;
  const model = createModel(service);
  await model.load();
  model.setDraft('请讲解 Agent');
  await model.requestSend();
  return model;
}

export default function previewFlowTest() {
  describe('PreviewFlow', () => {
    it('reconcilesStreamVersionsWithoutChangingDurableRevision', 0, () => {
      const model = new ChatViewModel(new FakeChatService());
      const first = sampleTask('running', 5);
      first.streamRevision = 2;
      first.previews = [{ draftId: 'draft-1', order: 0, text: '第一段', revision: 2 }];
      model.applyTask(first);
      const latest = copyTask(first);
      latest.streamRevision = 3;
      latest.previews = [{ draftId: 'draft-1', order: 0, text: '完整第一段', revision: 3 }];
      model.applyTask(latest);
      model.applyTask(first);
      expect(model.state.replyPreviews[0].text).assertEqual('完整第一段');
      expect(model.state.task?.revision).assertEqual(5);
      const next = sampleTask('running', 1);
      next.taskId = 'another-task';
      model.applyTask(next);
      expect(model.state.replyPreviews.length).assertEqual(0);
    });

    it('showsTwoIndependentPreviewsBeforeSavingAndCommitsOneAtATime', 0, async () => {
      const service = new FakeChatService('empty');
      service.replyScenario = 'streaming_multiple';
      const model = await start(service);
      service.advance();
      service.advance();
      service.advance();
      expect(model.state.messages.length).assertEqual(1);
      expect(model.state.replyPreviews.length).assertEqual(2);
      expect(model.state.replyPreviews[0].order).assertEqual(0);
      expect(model.state.replyPreviews[1].order).assertEqual(1);
      const revision = model.state.task!.revision;
      service.advance();
      service.advance();
      expect(model.state.task?.revision).assertEqual(revision);
      service.advance();
      expect(model.state.messages.length).assertEqual(2);
      expect(model.state.replyPreviews.length).assertEqual(1);
      expect(model.state.messagePreviewIds.get(model.state.messages[1].messageId))
        .assertEqual(model.state.task!.taskId + '-draft-1');
      service.advance();
      service.advance();
      expect(model.state.messages.length).assertEqual(3);
      expect(model.state.replyPreviews.length).assertEqual(0);
      expect(model.state.phase).assertEqual('ready');
      model.dispose();
    });

    it('previewDurableVersionRejectsStaleTerminalSnapshot', 0, async () => {
      const service = new FakeChatService('empty');
      const model = await start(service);
      const current = model.state.task!;
      service.emit({ id: 'new-version', event: 'reply_preview', chatId: current.chatId,
        taskId: current.taskId, requestId: current.requestId, taskRevision: 8,
        streamRevision: 1, preview: { draftId: 'draft-1', order: 0, text: '仍在生成', revision: 1 } });
      const older = copyTask(current);
      older.status = 'completed';
      older.revision = 4;
      model.applyTask(older);
      expect(model.state.phase).assertEqual('processing');
      expect(model.state.replyPreviews[0].text).assertEqual('仍在生成');
      model.dispose();
    });

    it('discardsRejectedDraftAndPreventsItsResurrection', 0, async () => {
      const service = new FakeChatService('empty');
      const model = await start(service);
      service.publishPreview('rejected', '临时正文');
      service.discardPreview('rejected');
      service.publishPreview('rejected', '迟到正文');
      expect(model.state.replyPreviews.length).assertEqual(0);
      service.publishPreview('corrected', '正确正文', 1);
      expect(model.state.replyPreviews[0].draftId).assertEqual('corrected');
      model.dispose();
    });

    it('savesUnknownDraftAndDeduplicatesReplayedFacts', 0, async () => {
      const service = new FakeChatService('empty');
      const model = await start(service);
      const current = model.state.task!;
      const saved = sampleMessage('saved-unknown', 11, '已保存');
      service.savePreview(saved, 'unknown-draft');
      service.emit({ id: 'replay', event: 'message_saved', chatId: current.chatId,
        taskId: current.taskId, requestId: current.requestId, taskRevision: 2,
        streamRevision: 1, committedDraftId: 'unknown-draft', message: saved });
      service.publishPreview('unknown-draft', '晚到的重复');
      expect(model.state.messages.length).assertEqual(2);
      expect(model.state.replyPreviews.length).assertEqual(0);
      model.dispose();
    });

    it('recoversSavedMessageFromTerminalAfterLostCommitEvent', 0, async () => {
      const service = new FakeChatService('empty');
      const model = await start(service);
      service.publishPreview('lost-commit', '临时正文');
      const saved = sampleMessage('saved-final', 11, '正式正文');
      service.savePreview(saved, 'lost-commit', false);
      const terminal = await service.getTask(model.state.task!.taskId);
      terminal.status = 'completed';
      terminal.revision++;
      terminal.previews = [];
      terminal.streamRevision = 0;
      service.emit({ id: 'terminal', event: 'task_finished', chatId: terminal.chatId,
        taskId: terminal.taskId, requestId: terminal.requestId, task: terminal });
      expect(model.state.messages[1].content).assertEqual('正式正文');
      expect(model.state.replyPreviews.length).assertEqual(0);
      expect(model.state.phase).assertEqual('ready');
      model.dispose();
    });

    it('freezesOnStopAndClearsUncommittedTextOnlyAtTerminal', 0, async () => {
      const service = new FakeChatService('empty');
      const model = await start(service);
      service.publishPreview('stop-draft', '停止前正文');
      await model.requestStop();
      const current = model.state.task!;
      service.emit({ id: 'late-preview', event: 'reply_preview', chatId: current.chatId,
        taskId: current.taskId, requestId: current.requestId, taskRevision: current.revision,
        streamRevision: 99,
        preview: { draftId: 'stop-draft', order: 0, text: '不能继续显示', revision: 99 } });
      expect(model.state.replyPreviews[0].text).assertEqual('停止前正文');
      expect(model.state.previewsFrozen).assertTrue();
      expect(model.state.canSend).assertFalse();
      service.advance();
      expect(model.state.task?.status).assertEqual('cancelled');
      expect(model.state.replyPreviews.length).assertEqual(0);
      expect(model.state.messages.length).assertEqual(1);
      model.dispose();
    });
  });
}
