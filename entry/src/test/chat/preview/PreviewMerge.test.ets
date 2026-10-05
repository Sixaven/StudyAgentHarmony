import { describe, expect, it } from '@ohos/hypium';
import { ChatObserver, ChatSubscription } from '../../../main/ets/chat/contracts/ChatService';
import { ChatViewModel } from '../../../main/ets/chat/state/ChatViewModel';
import { FakeChatService } from '../../../main/ets/chat/demo/FakeChatService';
import { copyTask } from '../../../main/ets/chat/demo/FakeReplies';
import { previewPrefixes, sampleMessage, samplePreview, samplePreviewTask }
  from '../../../main/ets/chat/demo/ChatFixtures';

class CapturedPreviewService extends FakeChatService {
  callbacks: ChatObserver[] = [];

  subscribe(taskId: string, observer: ChatObserver): ChatSubscription {
    this.callbacks.push(observer);
    return super.subscribe(taskId, observer);
  }
}

async function start(service: FakeChatService): Promise<ChatViewModel> {
  service.autoAdvance = false;
  const model = new ChatViewModel(service);
  await model.load();
  model.setDraft('请解释 Agent');
  await model.requestSend();
  return model;
}

export default function previewMergeTest() {
  describe('PreviewMerge', () => {
    it('replacesCumulativeTextAndIgnoresRepeatedOrOlderEvents', 0, async () => {
      const service = new FakeChatService('empty');
      const model = await start(service);
      const prefixes = previewPrefixes();
      service.publishPreview('reply', prefixes[0]);
      service.publishPreview('reply', prefixes[1]);
      const latest = await service.getTask(model.state.task!.taskId);
      service.emit({ id: 'repeat', event: 'reply_preview', chatId: latest.chatId,
        taskId: latest.taskId, requestId: latest.requestId, taskRevision: latest.revision,
        streamRevision: latest.streamRevision, preview: latest.previews[0] });
      service.emit({ id: 'older', event: 'reply_preview', chatId: latest.chatId,
        taskId: latest.taskId, requestId: latest.requestId, taskRevision: latest.revision,
        streamRevision: 1, preview: samplePreview('reply', 0, prefixes[0], 1) });
      expect(model.state.replyPreviews.length).assertEqual(1);
      expect(model.state.replyPreviews[0].text).assertEqual(prefixes[1]);
      expect(model.state.messages.length).assertEqual(1);
      expect(model.state.task!.revision).assertEqual(1);
      model.dispose();
    });

    it('updatesSameDurableRevisionAndSortsIndependentDraftsByOrder', 0, () => {
      const model = new ChatViewModel(new FakeChatService('empty'));
      const initial = samplePreviewTask(3, 7);
      model.applyTask(initial);
      const updated = copyTask(initial);
      updated.streamRevision = 4;
      updated.previews[1] = samplePreview(initial.taskId + '-reply', 0, '更新后的累计正文', 4);
      model.applyTask(updated);
      expect(model.state.replyPreviews[0].draftId).assertEqual(initial.taskId + '-reply');
      expect(model.state.replyPreviews[0].text).assertEqual('更新后的累计正文');
      expect(model.state.replyPreviews[1].order).assertEqual(1);
      expect(model.state.task!.revision).assertEqual(7);
      model.dispose();
    });

    it('oldSnapshotStillAddsSavedFactsWithoutClearingNewPreviews', 0, () => {
      const model = new ChatViewModel(new FakeChatService('empty'));
      const newest = samplePreviewTask(9, 5);
      model.applyTask(newest);
      const old = copyTask(newest);
      old.streamRevision = 2;
      old.previews = [];
      old.savedMessages = [sampleMessage('missed-fact', 12, '保存通知遗漏的正式正文')];
      model.applyTask(old);
      expect(model.state.replyPreviews.length).assertEqual(2);
      expect(model.state.replyPreviews[0].revision).assertEqual(9);
      expect(model.state.messages[0].messageId).assertEqual('missed-fact');
      expect(model.state.task!.status).assertEqual('running');
      model.dispose();
    });

    it('previewEventDurableVersionBlocksOlderHttpSnapshotEvenWithLargerStreamCounter', 0,
      async () => {
        const service = new FakeChatService('empty');
        const model = await start(service);
        const old = await service.getTask(model.state.task!.taskId);
        service.emit({ id: 'new-revision', event: 'reply_preview', chatId: old.chatId,
          taskId: old.taskId, requestId: old.requestId, taskRevision: 2,
          streamRevision: 3, preview: samplePreview('new-draft', 0, '当前正文', 3) });
        old.streamRevision = 20;
        old.previews = [];
        old.savedMessages.push(sampleMessage('old-snapshot-fact', 12, '独立保存成果'));
        model.applyTask(old);
        expect(model.state.replyPreviews[0].text).assertEqual('当前正文');
        expect(model.state.messages.length).assertEqual(2);
        model.dispose();
      });

    it('foreignEnvelopeAndNestedSnapshotDoNotTouchCurrentTask', 0, async () => {
      const service = new CapturedPreviewService('empty');
      const model = await start(service);
      const current = model.state.task!;
      service.publishPreview('current-draft', '可信正文');
      service.callbacks[0].onEvent({ id: 'foreign-chat', event: 'reply_preview',
        chatId: 'foreign-chat', taskId: current.taskId, requestId: current.requestId,
        taskRevision: current.revision, streamRevision: 99,
        preview: samplePreview('foreign-draft', 0, '错误正文', 99) });
      service.callbacks[0].onEvent({ id: 'foreign-request', event: 'reply_preview',
        chatId: current.chatId, taskId: current.taskId, requestId: 'foreign-request',
        taskRevision: current.revision, streamRevision: 99,
        preview: samplePreview('foreign-draft', 0, '错误正文', 99) });
      const foreign = copyTask(current);
      foreign.requestId = 'foreign-request';
      foreign.status = 'completed';
      foreign.revision++;
      service.callbacks[0].onEvent({ id: 'foreign-snapshot', event: 'task_finished',
        chatId: current.chatId, taskId: current.taskId, requestId: current.requestId, task: foreign });
      expect(model.state.replyPreviews[0].text).assertEqual('可信正文');
      expect(model.state.task!.status).assertEqual('running');
      model.dispose();
    });

    it('switchingTaskInvalidatesOldSubscriptionAndUsesIndependentVersions', 0, async () => {
      const service = new CapturedPreviewService('empty');
      const model = await start(service);
      const old = copyTask(model.state.task!);
      const next = samplePreviewTask(1, 1, 'next-task');
      model.applyTask(next);
      old.status = 'completed';
      old.revision = 100;
      old.savedMessages.push(sampleMessage('late-old-message', 12, '旧订阅成果'));
      service.callbacks[0].onEvent({ id: 'old-terminal', event: 'task_finished',
        chatId: old.chatId, taskId: old.taskId, requestId: old.requestId, task: old });
      service.callbacks[0].onEvent({ id: 'old-preview', event: 'reply_preview',
        chatId: old.chatId, taskId: old.taskId, requestId: old.requestId,
        taskRevision: 100, streamRevision: 100,
        preview: samplePreview('old-draft', 0, '旧订阅正文', 100) });
      expect(model.state.task!.taskId).assertEqual('next-task');
      expect(model.state.replyPreviews[0].revision).assertEqual(1);
      expect(model.state.messages.length).assertEqual(1);
      model.dispose();
    });

    it('snapshotObjectsCannotMutateVisiblePreviewAfterMerge', 0, () => {
      const model = new ChatViewModel(new FakeChatService('empty'));
      const snapshot = samplePreviewTask(2);
      model.applyTask(snapshot);
      snapshot.previews[1].text = '调用者之后修改了样例';
      expect(model.state.replyPreviews[0].text).assertEqual(previewPrefixes()[2]);
      model.dispose();
    });
  });
}
