import { describe, expect, it } from '@ohos/hypium';
import { formalReplyKey, previewReplyKey, ReplyPresentationState } from '../../../main/ets/chat/preview/ReplyPresentationState';

export default function presentationStateTest() {
  describe('ReplyPresentationState', () => {
    it('retainsExpansionForTheSameDraftAndBlockPosition', 0, () => {
      const state = new ReplyPresentationState();
      state.retainPreviews('task-a', ['draft']);
      const key = previewReplyKey('task-a', 'draft');
      state.setExpanded(key, '2', true);
      state.retainCodeBlocks(key, ['2', '4']);
      state.retainPreviews('task-a', ['draft']);
      expect(state.isExpanded(key, '2')).assertTrue();
      expect(state.isExpanded(previewReplyKey('task-b', 'draft'), '2')).assertFalse();
    });

    it('transfersOnlyTheExplicitAssociationAndOnlyOnce', 0, () => {
      const state = new ReplyPresentationState();
      state.retainPreviews('task', ['draft']);
      const preview = previewReplyKey('task', 'draft');
      const formal = formalReplyKey('message');
      state.setExpanded(preview, '1', true);
      expect(state.transfer('task', 'draft', 'message')).assertTrue();
      expect(state.isExpanded(preview, '1')).assertFalse();
      expect(state.isExpanded(formal, '1')).assertTrue();
      state.setExpanded(formal, '1', false);
      expect(state.transfer('task', 'draft', 'message')).assertFalse();
      expect(state.isExpanded(formal, '1')).assertFalse();
    });

    it('doesNotGuessAnUnknownAssociationOrAFormalIdentity', 0, () => {
      const state = new ReplyPresentationState();
      state.retainPreviews('task', ['known']);
      state.setExpanded(previewReplyKey('task', 'known'), '0', true);
      expect(state.transfer('task', 'unknown', 'message')).assertFalse();
      expect(state.isExpanded(formalReplyKey('message'), '0')).assertFalse();
      expect(state.isExpanded(previewReplyKey('task', 'known'), '0')).assertTrue();
    });

    it('prunesBlocksMissingFromTheFinalReply', 0, () => {
      const state = new ReplyPresentationState();
      state.retainPreviews('task', ['draft']);
      const preview = previewReplyKey('task', 'draft');
      const formal = formalReplyKey('message');
      state.setExpanded(preview, '0', true);
      state.setExpanded(preview, '2', true);
      state.transfer('task', 'draft', 'message');
      state.retainCodeBlocks(formal, ['0']);
      expect(state.isExpanded(formal, '0')).assertTrue();
      expect(state.isExpanded(formal, '2')).assertFalse();
    });

    it('releasesDiscardedAndPreviousTaskPreviewsButKeepsFormalState', 0, () => {
      const state = new ReplyPresentationState();
      state.retainPreviews('task-a', ['saved', 'discarded']);
      state.setExpanded(previewReplyKey('task-a', 'saved'), '0', true);
      state.setExpanded(previewReplyKey('task-a', 'discarded'), '0', true);
      state.transfer('task-a', 'saved', 'message');
      state.retainPreviews('task-a', []);
      expect(state.isExpanded(previewReplyKey('task-a', 'discarded'), '0')).assertFalse();
      state.retainPreviews('task-a', ['draft']);
      state.setExpanded(previewReplyKey('task-a', 'draft'), '0', true);
      state.retainPreviews('task-b', ['draft']);
      expect(state.isExpanded(previewReplyKey('task-a', 'draft'), '0')).assertFalse();
      expect(state.isExpanded(formalReplyKey('message'), '0')).assertTrue();
      state.clear();
      expect(state.expandedByReply.size).assertEqual(0);
    });
  });
}
