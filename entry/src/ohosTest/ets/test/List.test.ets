import streamingRealTest from './StreamingReal.test';
import previewViewTest from './PreviewView.test';
import chatFlowTest from './ChatFlow.test';
import abilityTest from './Ability.test';

export default function testsuite() {
  abilityTest();
  streamingRealTest();
  chatFlowTest();
  previewViewTest();
}
