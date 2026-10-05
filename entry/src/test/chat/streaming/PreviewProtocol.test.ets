import { describe, it, expect } from '@ohos/hypium';
import { sampleTask, sampleMessage } from '../../../main/ets/chat/demo/ChatFixtures';
import { chatEvent } from '../../../main/ets/chat/streaming/ChatEvents';
import { SseDecoder, SseFrame } from '../../../main/ets/chat/streaming/SseDecoder';
import { task, parseJson } from '../../../main/ets/chat/transport/ResponseValidation';
import { ProtocolTransport, frame, utf8, SsePayload } from '../transport/ProtocolTransport';
import { ChatApi } from '../../../main/ets/chat/transport/ChatApi';
import { ChatEvent } from '../../../main/ets/chat/contracts/ChatTask';

function expectFailure(action: () => void): void {
  let failed = false;
  try {
    action();
  } catch {
    failed = true;
  }
  expect(failed).assertTrue();
}

export default function previewProtocolTest() {
  describe('PreviewProtocol', () => {
    it('acceptsPublishedPreviewsAndOldEmptySnapshots', 0, () => {
      const snapshot = sampleTask('running');
      snapshot.streamRevision = 5;
      snapshot.previews = [{ draftId: 'draft-1', order: 0, text: '中文😀', revision: 5 }];
      const decoded = task(parseJson(JSON.stringify(snapshot)));
      expect(decoded.previews[0].text).assertEqual('中文😀');
      expect(decoded.streamRevision).assertEqual(5);
      const old = JSON.stringify(sampleTask('running')).replace('"streamRevision":0,', '');
      expect(task(parseJson(old)).streamRevision).assertEqual(0);
    });

    it('rejectsUnversionedDuplicateAndTerminalPreviews', 0, () => {
      const snapshot = sampleTask('running');
      snapshot.previews = [{ draftId: 'draft-1', order: 0, text: '正文', revision: 1 }];
      expectFailure(() => { task(parseJson(JSON.stringify(snapshot))); });
      snapshot.streamRevision = 1;
      snapshot.previews.push({ draftId: 'draft-1', order: 1, text: '重复', revision: 1 });
      expectFailure(() => { task(parseJson(JSON.stringify(snapshot))); });
      snapshot.previews = [{ draftId: 'draft-1', order: 0, text: '正文', revision: 1 }];
      snapshot.status = 'failed';
      expectFailure(() => { task(parseJson(JSON.stringify(snapshot))); });
    });

    it('validatesPreviewAndDiscardEnvelope', 0, () => {
      const payload: SsePayload = { chatId: 'demo-chat', taskId: 'demo-task', requestId: 'demo-request',
        taskRevision: 1, streamRevision: 3,
        preview: { draftId: 'draft-1', order: 0, text: '累计全文', revision: 3 } };
      const event = chatEvent({ id: '2', event: 'reply_preview', data: JSON.stringify(payload) });
      expect(event?.preview?.text).assertEqual('累计全文');
      payload.preview!.revision = 2;
      expectFailure(() => { chatEvent({ id: '3', event: 'reply_preview', data: JSON.stringify(payload) }); });
      payload.draftId = 'draft-1';
      payload.reason = 'tool_rejected';
      expect(chatEvent({ id: '4', event: 'reply_discarded', data: JSON.stringify(payload) })?.draftId)
        .assertEqual('draft-1');
      payload.reason = 'unknown';
      expectFailure(() => { chatEvent({ id: '5', event: 'reply_discarded', data: JSON.stringify(payload) }); });
    });

    it('acceptsUnknownCommitIdentityAndLegacySavedEvents', 0, () => {
      const payload: SsePayload = { chatId: 'demo-chat', taskId: 'demo-task', requestId: 'demo-request',
        taskRevision: 2, message: sampleMessage('saved', 2, '正式全文'), streamRevision: 4,
        committedDraftId: 'not-seen-before' };
      const event = chatEvent({ id: '2', event: 'message_saved', data: JSON.stringify(payload) });
      expect(event?.committedDraftId).assertEqual('not-seen-before');
      const old: SsePayload = { chatId: 'demo-chat', taskId: 'demo-task', requestId: 'demo-request',
        taskRevision: 2, message: payload.message };
      const legacy = chatEvent({ id: '3', event: 'message_saved', data: JSON.stringify(old) });
      expect(legacy?.streamRevision).assertEqual(0);
      expect(legacy?.committedDraftId).assertEqual(null);
    });

    it('countsUtf8BytesIncludingEnvelopeAndResetsEachFrame', 0, () => {
      const bytes = utf8('id: 1\nevent: x\ndata: 中文😀\n\n');
      const frames: SseFrame[] = [];
      const decoder = new SseDecoder(bytes.length);
      for (let index = 0; index < bytes.length; index++) {
        decoder.push(bytes.subarray(index, index + 1), (value: SseFrame) => { frames.push(value); });
      }
      decoder.push(bytes, (value: SseFrame) => { frames.push(value); });
      decoder.finish();
      expect(frames.length).assertEqual(2);
      expectFailure(() => {
        new SseDecoder(bytes.length - 1).push(bytes, () => {});
      });
    });

    it('allowsFramesAboveOldOneMiCharacterBudget', 0, () => {
      const bytes = utf8('data: ' + 'x'.repeat(2 * 1024 * 1024) + '\n\n');
      let count = 0;
      const decoder = new SseDecoder();
      decoder.push(bytes, () => { count++; });
      decoder.finish();
      expect(count).assertEqual(1);
    });

    it('receivesPreviewCommitAndTerminalOnOneSubscription', 0, () => {
      const transport = new ProtocolTransport();
      const events: ChatEvent[] = [];
      let errors = 0;
      new ChatApi(transport).subscribe('demo-task', {
        onEvent: (event: ChatEvent) => { events.push(event); }, onError: () => { errors++; }
      });
      const identity: SsePayload = { chatId: 'demo-chat', taskId: 'demo-task', requestId: 'demo-request',
        task: sampleTask('running') };
      transport.observers[0].onData(frame(1, 'task_snapshot', identity));
      const preview: SsePayload = { chatId: identity.chatId, taskId: identity.taskId, requestId: identity.requestId,
        taskRevision: 1, streamRevision: 1,
        preview: { draftId: 'draft-1', order: 0, text: '字节分块😀', revision: 1 } };
      const bytes = frame(2, 'reply_preview', preview);
      for (let index = 0; index < bytes.length; index++) {
        transport.observers[0].onData(bytes.subarray(index, index + 1));
      }
      transport.observers[0].onData(frame(3, 'message_saved', {
        chatId: identity.chatId, taskId: identity.taskId, requestId: identity.requestId,
        taskRevision: 2, streamRevision: 2, committedDraftId: 'draft-1',
        message: sampleMessage('saved', 2, '字节分块😀')
      }));
      identity.task = sampleTask('completed', 3);
      transport.observers[0].onData(frame(4, 'task_finished', identity));
      expect(events.length).assertEqual(4);
      expect(events[1].preview?.text).assertEqual('字节分块😀');
      expect(transport.disposed[0]).assertTrue();
      expect(errors).assertEqual(0);
    });
  });
}
