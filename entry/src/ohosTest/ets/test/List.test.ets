import debugFlowTest from './debug/DebugFlow.test';
import debugResetRealTest from './debug/DebugResetReal.test';
import streamingRealTest from './StreamingReal.test';
import previewViewTest from './PreviewView.test';
import chatFlowTest from './ChatFlow.test';
import abilityTest from './Ability.test';

export default function testsuite() {
  abilityTest();
  debugFlowTest();
  debugResetRealTest();
  streamingRealTest();
  chatFlowTest();
  previewViewTest();
}
