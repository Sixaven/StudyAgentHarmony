import previewMergeTest from './chat/preview/PreviewMerge.test';
import clientPreviewFlowTest from './chat/preview/PreviewFlow.test';
import presentationStateTest from './chat/preview/PresentationState.test';
import previewRefreshTest from './chat/preview/PreviewRefresh.test';
import previewProtocolTest from './chat/streaming/PreviewProtocol.test';
import previewFlowTest from './chat/streaming/PreviewFlow.test';
import previewRecoveryTest from './chat/streaming/PreviewRecovery.test';
import stopFlowTest from './chat/recovery/StopFlow.test';
import retryFlowTest from './chat/recovery/RetryFlow.test';
import recoveryFlowTest from './chat/recovery/RecoveryFlow.test';
import chatApiTest from './chat/transport/ChatApi.test';
import sseDecoderTest from './chat/transport/SseDecoder.test';
import taskEventsTest from './chat/state/TaskEvents.test';
import sendFlowTest from './chat/state/SendFlow.test';
import markdownTest from './chat/content/Markdown.test';
import localUnitTest from './LocalUnit.test';
import chatStateTest from './chat/state/ChatState.test';

export default function testsuite() {
  localUnitTest();
  previewMergeTest();
  clientPreviewFlowTest();
  presentationStateTest();
  previewRefreshTest();
  chatStateTest();
  sendFlowTest();
  markdownTest();
  chatApiTest();
  sseDecoderTest();
  taskEventsTest();
  stopFlowTest();
  retryFlowTest();
  recoveryFlowTest();
  previewProtocolTest();
  previewFlowTest();
  previewRecoveryTest();
}
