import { describe, it, expect } from '@ohos/hypium';
import { DebugViewModel } from '../../../main/ets/debug/state/DebugViewModel';
import { debugEntries } from '../../../main/ets/debug/contracts/DebugFeature';
import { FakeChatService } from '../../../main/ets/chat/demo/FakeChatService';
import { ChatViewModel } from '../../../main/ets/chat/state/ChatViewModel';

export default function debugPanelTest() {
  describe('DebugPanel', () => {
    it('registersExactlyThreeDetailsAndOneResetAction', 0, () => {
      expect(debugEntries.length).assertEqual(4);
      expect(debugEntries[3].id).assertEqual('reset-learning');
      expect(debugEntries[3].control).assertEqual('action');
    });
    it('returnsFromDetailToSheetWithoutTouchingChatDraft', 0, async () => {
      const service = new FakeChatService('empty');
      const chat = new ChatViewModel(service);
      await chat.load();
      chat.setDraft('保留草稿');
      const model = new DebugViewModel();
      model.openList();
      expect(model.state.sheetVisible).assertTrue();
      model.openDetail('environment');
      expect(model.state.sheetVisible).assertFalse();
      expect(model.state.detail).assertEqual('environment');
      model.back();
      expect(model.state.sheetVisible).assertTrue();
      model.close();
      expect(model.state.sheetVisible).assertFalse();
      expect(chat.state.draft).assertEqual('保留草稿');
      expect(service.stopCount).assertEqual(0);
      chat.dispose();
    });
    it('invalidatesReadsOnClosing', 0, () => {
      const model = new DebugViewModel();
      const generation = model.generation;
      model.close();
      expect(model.generation > generation).assertTrue();
    });
  });
}
