import { describe, it, expect } from '@ohos/hypium';
import { FloatingButtonPosition } from '../../../main/ets/debug/state/FloatingButtonPosition';
import { DebugViewModel } from '../../../main/ets/debug/state/DebugViewModel';
export default function debugInteractionTest() {
  describe('DebugInteraction', () => {
    it('clampsDragAndDoesNotActivateOnRelease', 0, () => {
      const position = new FloatingButtonPosition();
      position.resize(360, 500);
      position.beginPointer();
      position.beginDrag();
      position.move(-1000, -1000);
      position.endDrag();
      expect(position.x).assertEqual(8);
      expect(position.y).assertEqual(8);
      expect(position.canActivate()).assertFalse();
      position.beginPointer();
      expect(position.canActivate()).assertTrue();
      position.beginDrag();
      position.move(1000, 1000);
      position.endDrag();
      expect(position.x + position.buttonWidth <= 352).assertTrue();
      expect(position.y + position.buttonHeight <= 492).assertTrue();
    });
    it('reclampsAfterKeyboardAndViewportChangesIncludingDuringDrag', 0, () => {
      const position = new FloatingButtonPosition();
      position.resize(360, 500);
      position.beginDrag();
      position.move(0, 0);
      position.resize(200, 100);
      position.move(1000, 1000);
      expect(position.x + position.buttonWidth <= 192).assertTrue();
      expect(position.y + position.buttonHeight <= 92).assertTrue();
      position.endDrag();
      position.resize(30, 20);
      expect(position.x).assertEqual(0);
      expect(position.y).assertEqual(0);
      expect(position.buttonWidth).assertEqual(30);
      expect(position.buttonHeight).assertEqual(20);
      position.resize(400, 500);
      expect(position.x >= 0 && position.y >= 0).assertTrue();
      expect(position.x + position.buttonWidth <= 400).assertTrue();
    });
    it('checksEnvironmentOnEachOpenAndReturnWithoutReadingOtherDetails', 0, () => {
      const model = new DebugViewModel();
      let checks = 0;
      model.setEnvironmentCheck(() => { checks++; });
      model.openList();
      expect(checks).assertEqual(1);
      model.openDetail('execution');
      expect(checks).assertEqual(1);
      model.back();
      expect(checks).assertEqual(2);
      model.close();
      expect(checks).assertEqual(2);
    });
    it('requiresConfirmedChatAndCapabilitiesButKeepsRecoveryAvailable', 0, () => {
      const model = new DebugViewModel();
      expect(model.canReset('chat', false, false, false)).assertFalse();
      model.state.capabilities = {
        environment: true, execution: true, learningContext: true, resetLearning: true,
      };
      expect(model.canReset(null, false, false, false)).assertFalse();
      expect(model.canReset('chat', true, false, false)).assertFalse();
      expect(model.canReset('chat', false, false, false)).assertTrue();
      model.state.capabilities = null;
      expect(model.canReset(null, true, true, false)).assertTrue();
      expect(model.canReset('chat', true, true, true)).assertFalse();
    });
  });
}
