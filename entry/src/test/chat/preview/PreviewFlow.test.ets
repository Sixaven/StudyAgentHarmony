import { describe, expect, it } from '@ohos/hypium';
import { ChatViewModel } from '../../../main/ets/chat/state/ChatViewModel';
import { FakeChatService } from '../../../main/ets/chat/demo/FakeChatService';
import { copyTask } from '../../../main/ets/chat/demo/FakeReplies';
import {
  sampleCitation,
  sampleMessage,
  samplePreview,
  samplePreviewTask,
} from '../../../main/ets/chat/demo/ChatFixtures';

async function start(service: FakeChatService): Promise<ChatViewModel> {
  service.autoAdvance = false;
  const model = new ChatViewModel(service);
  await model.load();
  model.setDraft('请解释 Agent');
  await model.requestSend();
  model.setDraft('下一条尚未发送的草稿');
  return model;
}

export default function previewCommitFlowTest() {
  describe('PreviewCommitFlow', () => {
    it('unknownAndNullCommitIdsStillSaveFactsWithoutGuessingFromMessageDraftId', 0, async () => {
      const service = new FakeChatService('empty');
      const model = await start(service);
      service.publishPreview('unrelated', '仍在生成的正文');
      const withoutAssociation = sampleMessage('null-commit', 11, '整条正式回复');
      withoutAssociation.draftId = 'unrelated';
      service.savePreview(withoutAssociation, null);
      service.savePreview(sampleMessage('unknown-commit', 12, '未知预览的正式回复'), 'unseen');
      expect(model.state.messages.length).assertEqual(3);
      expect(model.state.replyPreviews[0].draftId).assertEqual('unrelated');
      expect(model.state.messagePreviewIds.has('null-commit')).assertFalse();
      expect(model.state.messagePreviewIds.get('unknown-commit')).assertEqual('unseen');
      expect(model.state.messages[1].draftId).assertEqual('unrelated');
      expect(model.state.draft).assertEqual('下一条尚未发送的草稿');
      model.dispose();
    });

    it('commitRemovesOnlyItsDraftAndReplayDoesNotTransferAgain', 0, async () => {
      const service = new FakeChatService('empty');
      const model = await start(service);
      service.publishPreview('first', '第一条预览', 0);
      service.publishPreview('second', '第二条预览', 1);
      const message = sampleMessage('first-saved', 11, '保存后修正的第一条');
      service.savePreview(message, 'first');
      const current = model.state.task!;
      const associations = model.state.messagePreviewIds;
      service.emit({
        id: 'repeat-save',
        event: 'message_saved',
        chatId: current.chatId,
        taskId: current.taskId,
        requestId: current.requestId,
        taskRevision: 2,
        streamRevision: 3,
        committedDraftId: 'first',
        message: message,
      });
      service.publishPreview('first', '保存后的迟到正文');
      expect(model.state.messages.length).assertEqual(2);
      expect(model.state.messages[1].content).assertEqual('保存后修正的第一条');
      expect(model.state.replyPreviews.length).assertEqual(1);
      expect(model.state.replyPreviews[0].draftId).assertEqual('second');
      expect(model.state.messagePreviewIds === associations).assertTrue();
      expect(model.state.messagePreviewIds.size).assertEqual(1);
      model.dispose();
    });

    it('discardTombstoneSurvivesLatePreviewAndEqualVersionSnapshot', 0, async () => {
      const service = new FakeChatService('empty');
      const model = await start(service);
      service.publishPreview('discarded', '不能保存的正文');
      service.discardPreview('discarded');
      service.publishPreview('discarded', '迟到的同稿正文');
      const late = await service.getTask(model.state.task!.taskId);
      model.applyTask(late);
      expect(model.state.replyPreviews.length).assertEqual(0);
      service.publishPreview('replacement', '新的有效稿', 1);
      expect(model.state.replyPreviews[0].draftId).assertEqual('replacement');
      expect(model.state.messagePreviewIds.size).assertEqual(0);
      model.dispose();
    });

    it('oldTerminalAddsFactsButCannotClearCurrentPreviews', 0, () => {
      const model = new ChatViewModel(new FakeChatService('empty'));
      const active = samplePreviewTask(15, 5);
      model.applyTask(active);
      const old = copyTask(active);
      old.revision = 4;
      old.status = 'completed';
      old.streamRevision = 0;
      old.previews = [];
      old.savedMessages = [sampleMessage('historical-saved', 12, '遗漏的已保存成果')];
      model.applyTask(old);
      expect(model.state.task!.status).assertEqual('running');
      expect(model.state.replyPreviews.length).assertEqual(2);
      expect(model.state.messages[0].content).assertEqual('遗漏的已保存成果');
      model.dispose();
    });

    it('validZeroStreamTerminalRepairsMissingSaveAndWinsOverLateActiveSnapshot', 0, () => {
      const model = new ChatViewModel(new FakeChatService('empty'));
      const active = samplePreviewTask(50, 3);
      model.applyTask(active);
      const terminal = copyTask(active);
      terminal.revision = 4;
      terminal.status = 'completed';
      terminal.streamRevision = 0;
      terminal.previews = [];
      terminal.savedMessages = [sampleMessage('terminal-saved', 12, '最终保存正文')];
      model.applyTask(terminal);
      const late = copyTask(active);
      late.revision = 4;
      late.streamRevision = 100;
      late.previews = [samplePreview('late', 0, '终态后的迟到正文', 100)];
      model.applyTask(late);
      expect(model.state.task!.status).assertEqual('completed');
      expect(model.state.replyPreviews.length).assertEqual(0);
      expect(model.state.messages[0].content).assertEqual('最终保存正文');
      expect(model.state.messagePreviewIds.size).assertEqual(0);
      model.dispose();
    });

    it('newTaskClearsAssociationsAndTombstonesWhileKeepingSavedMessagesAndDraft', 0, async () => {
      const service = new FakeChatService('empty');
      const model = await start(service);
      service.publishPreview('shared-draft-id', '第一任务预览');
      service.savePreview(sampleMessage('original-saved', 11, '历史正式消息'), 'shared-draft-id');
      const next = samplePreviewTask(1, 1, 'next-task');
      next.previews = [samplePreview('shared-draft-id', 0, '第二任务预览', 1)];
      model.applyTask(next);
      expect(model.state.messagePreviewIds.size).assertEqual(0);
      expect(model.state.replyPreviews[0].text).assertEqual('第二任务预览');
      expect(model.state.messages[1].content).assertEqual('历史正式消息');
      expect(model.state.draft).assertEqual('下一条尚未发送的草稿');
      model.dispose();
    });

    it('controlledMultiReplyScenarioShowsUnsavedTextAndCommitsDraftsIndividually', 0, async () => {
      const service = new FakeChatService('empty');
      service.replyScenario = 'streaming_multiple';
      const model = await start(service);
      service.advance();
      service.advance();
      service.advance();
      expect(model.state.messages.length).assertEqual(1);
      expect(model.state.replyPreviews.length).assertEqual(2);
      service.advance();
      service.advance();
      service.advance();
      expect(model.state.messages.length).assertEqual(2);
      expect(model.state.replyPreviews.length).assertEqual(1);
      expect(model.state.replyPreviews[0].order).assertEqual(1);
      service.advance();
      expect(model.state.messages.length).assertEqual(3);
      expect(model.state.replyPreviews.length).assertEqual(0);
      service.advance();
      expect(model.state.task!.status).assertEqual('completed');
      model.dispose();
    });

    it('terminalOnlyScenarioRepairsWithoutInventingCommitAssociation', 0, async () => {
      const service = new FakeChatService('empty');
      service.replyScenario = 'streaming_terminal_snapshot';
      const model = await start(service);
      service.advance();
      service.advance();
      service.advance();
      service.advance();
      expect(model.state.messages.length).assertEqual(1);
      expect(model.state.replyPreviews.length).assertEqual(1);
      service.advance();
      expect(model.state.messages.length).assertEqual(2);
      expect(model.state.replyPreviews.length).assertEqual(0);
      expect(model.state.messagePreviewIds.size).assertEqual(0);
      expect(model.state.task!.streamRevision).assertEqual(0);
      model.dispose();
    });

    it('finalChangedScenarioUsesSavedContentInsteadOfPreviewText', 0, async () => {
      const service = new FakeChatService('empty');
      service.replyScenario = 'streaming_final_changed';
      const model = await start(service);
      service.advance();
      service.advance();
      service.advance();
      const previewText = model.state.replyPreviews[0].text;
      service.advance();
      expect(model.state.replyPreviews.length).assertEqual(0);
      expect(model.state.messages[1].content === previewText).assertFalse();
      expect(model.state.messages[1].content.includes('从一个最小 Agent 开始')).assertTrue();
      expect(model.state.messages[1].citations.length).assertEqual(2);
      model.dispose();
    });

    it('copiedTaskAndAcceptedResponseAreDetachedFromFutureSampleMutations', 0, async () => {
      const original = samplePreviewTask(2);
      original.savedMessages = [sampleMessage('saved', 11, '原始正文')];
      original.savedMessages[0].citations = [sampleCitation('1')];
      original.error = { code: 'sample', message: '原始错误', details: { existingTaskId: 'next' } };
      const snapshot = copyTask(original);
      original.savedMessages[0].content = '后来修改的正文';
      original.savedMessages[0].citations[0].location.sectionPath.push('later');
      original.savedMessages[0].citations[0].text = '后来修改的引用';
      original.previews[0].text = '后来修改的预览';
      original.error.message = '后来修改的错误';
      original.error.details!.existingTaskId = 'another-next';
      expect(snapshot.savedMessages[0].content).assertEqual('原始正文');
      expect(snapshot.savedMessages[0].citations[0].location.sectionPath.length).assertEqual(2);
      expect(snapshot.savedMessages[0].citations[0].text).assertEqual(
        '工具提供受控能力，状态记录执行进度。',
      );
      expect(snapshot.previews[0].text).assertEqual('想一想：工具结果为什么还要保存？');
      expect(snapshot.error!.message).assertEqual('原始错误');
      expect(snapshot.error!.details!.existingTaskId).assertEqual('next');
      const service = new FakeChatService('empty');
      service.autoAdvance = false;
      const accepted = await service.send({
        requestId: 'detached-send',
        expectedChatId: 'demo-chat',
        text: '保留输入',
      });
      accepted.userMessage.content = '调用者修改';
      accepted.task.savedMessages[0].content = '调用者修改任务';
      const loaded = await service.getTask(accepted.task.taskId);
      expect(loaded.savedMessages[0].content).assertEqual('保留输入');
    });
  });
}
