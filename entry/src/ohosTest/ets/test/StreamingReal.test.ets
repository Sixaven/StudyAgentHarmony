import { describe, expect, it } from '@ohos/hypium';
import { Driver, ON } from '@ohos.UiTest';
import { abilityDelegatorRegistry } from '@kit.TestKit';
import { getChatViewModel } from '../../../main/ets/chat/bootstrap/ChatDependencies';
import { chatConfiguration } from '../../../main/ets/chat/bootstrap/ChatConfig';
import { ChatApi } from '../../../main/ets/chat/transport/ChatApi';
import { RcpTransport } from '../../../main/ets/chat/transport/RcpTransport';
import { isActiveTask } from '../../../main/ets/chat/contracts/ChatTask';

async function tick(ms: number = 150): Promise<void> {
  await new Promise<void>((resolve) => {
    setTimeout(() => resolve(), ms);
  });
}
async function waitUntil(check: () => boolean, description: string): Promise<void> {
  for (let attempt = 0; attempt < 400; attempt++) {
    if (check()) {
      return;
    }
    await tick();
  }
  throw new Error('Timed out: ' + description);
}
async function send(driver: Driver, text: string): Promise<void> {
  const model = getChatViewModel();
  model.setDraft(text);
  await tick();
  await (await driver.findComponent(ON.id('chat-send'))).click();
  await waitUntil(
    () => model.state.task !== null && isActiveTask(model.state.task),
    'accepted task',
  );
}
async function preview(driver: Driver): Promise<string> {
  const model = getChatViewModel();
  await waitUntil(() => model.state.replyPreviews.length > 0, 'body preview');
  const draftId = model.state.replyPreviews[0].draftId;
  const latest = await driver.findComponents(ON.id('chat-latest'));
  if (latest !== null && latest !== undefined && latest.length > 0) {
    await latest[0].click();
  }
  await tick(200);
  try {
    await driver.assertComponentExist(ON.id('chat-preview-' + draftId));
  } catch (_) {
    throw new Error(
      'Preview visibility: ' +
        model.state
          .task!.savedMessages.filter((message) => message.role === 'user')
          .map((message) => message.content)
          .join('|') +
        ', phase=' +
        model.state.phase,
    );
  }
  return draftId;
}
async function terminal(): Promise<void> {
  const model = getChatViewModel();
  await waitUntil(() => !isActiveTask(model.state.task), 'terminal SSE');
  expect(model.state.replyPreviews.length).assertEqual(0);
}

export default function streamingRealTest() {
  describe('StreamingReal', () => {
    const parameters = abilityDelegatorRegistry.getArguments().parameters;
    if (chatConfiguration.mode === 'real' && parameters['-s streamingReal'] === 'true') {
      it(
        'streamsThroughRealSseRecoversAndPreservesCommittedFeedbackOnFailureAndRetry',
        0,
        async () => {
          const delegator = abilityDelegatorRegistry.getAbilityDelegator();
          await delegator.startAbility({
            bundleName: 'com.example.studyagent',
            abilityName: 'EntryAbility',
          });
          const driver = Driver.create();
          await driver.delayMs(600);
          const model = getChatViewModel();
          const api = new ChatApi(new RcpTransport(chatConfiguration));
          try {
            await waitUntil(() => model.state.initialized, 'online initial snapshot');
            await send(driver, '学习 Agent');
            await waitUntil(() => model.state.replyPreviews.length > 0, 'first partial text');
            const firstText = model.state.replyPreviews[0].text;
            const draftId = await preview(driver);
            const before = await api.loadChat();
            expect(before.activeTask !== null).assertTrue();
            expect(
              before.activeTask!.savedMessages.filter(
                (message) => message.role === 'assistant' && message.content.startsWith('演示题'),
              ).length,
            ).assertEqual(0);
            await tick(450);
            expect(model.state.replyPreviews[0].text.length > firstText.length).assertTrue();
            await terminal();
            expect(model.state.task!.status).assertEqual('completed');
            const questionId = model.state.task!.savedMessages.find(
              (message) => message.role === 'assistant' && message.content.startsWith('演示题'),
            )!.messageId;
            expect(model.state.messagePreviewIds.get(questionId)).assertEqual(draftId);
            await driver.assertComponentExist(ON.id('chat-message-' + questionId));

            await send(driver, '追问：Runtime 是什么？');
            const followDraft = await preview(driver);
            const followTaskId = model.state.task!.taskId;
            // Close the real RCP subscription; service execution continues and load reconnects via a snapshot.
            model.dispose();
            await tick(400);
            const disconnected = await api.loadChat();
            expect(disconnected.activeTask!.taskId).assertEqual(followTaskId);
            expect(disconnected.activeTask!.previews[0].draftId).assertEqual(followDraft);
            await model.load();
            expect(model.state.replyPreviews[0].draftId).assertEqual(followDraft);
            await terminal();
            expect(
              model.state.messages.filter((message) => message.messageId === questionId).length,
            ).assertEqual(1);

            await send(driver, '回答：Runtime 执行经过校验的工具。');
            await preview(driver);
            await terminal();
            expect(model.state.task!.status).assertEqual('failed');
            expect(model.state.task!.canRetry).assertTrue();
            const feedback = model.state.task!.savedMessages.find(
              (message) =>
                message.role === 'assistant' && message.content.startsWith('演示预设评价'),
            )!;
            expect(feedback !== undefined).assertTrue();
            const failedTaskId = model.state.task!.taskId;
            const userMessageId = model.state.task!.userMessageId;
            await model.requestRetry();
            await waitUntil(() => model.state.task!.taskId !== failedTaskId, 'new retry identity');
            await terminal();
            expect(model.state.task!.status).assertEqual('completed');
            expect(model.state.task!.userMessageId).assertEqual(userMessageId);
            expect(
              model.state.messages.filter((message) => message.messageId === feedback.messageId)
                .length,
            ).assertEqual(1);
            expect(
              model.state.messages.filter((message) => message.messageId === userMessageId).length,
            ).assertEqual(1);

            await send(driver, '追问：Runtime 为什么要校验工具？');
            await preview(driver);
            await model.requestStop();
            await terminal();
            expect(model.state.task!.status).assertEqual('cancelled');
            expect(
              model.state.messages.some((message) => message.messageId === feedback.messageId),
            ).assertTrue();
            await model.load();
            expect(model.state.replyPreviews.length).assertEqual(0);
            console.info('STREAMING_REAL_CLOSED_LOOP_PASS');
          } finally {
            api.close();
          }
        },
      );

      if (parameters['-s streamingRestart'] === 'true') {
        it('recoversAfterSupplierServerProcessRestartWithoutReplayingGeneration', 0, async () => {
          const driver = Driver.create();
          await driver.delayMs(600);
          const model = getChatViewModel();
          const api = new ChatApi(new RcpTransport(chatConfiguration));
          try {
            await send(driver, '追问：服务重启检查 Runtime');
            await preview(driver);
            const taskId = model.state.task!.taskId;
            // The host harness kills and restarts only its isolated acceptance server.
            console.info('STREAMING_RESTART_READY');
            await tick(1200);
            let recovered = false;
            for (let attempt = 0; attempt < 100; attempt++) {
              try {
                const snapshot = await api.loadChat();
                if (
                  snapshot.latestTask?.taskId === taskId &&
                  snapshot.latestTask.reason === 'server_restarted'
                ) {
                  recovered = true;
                  break;
                }
              } catch (_) {}
              await tick(200);
            }
            expect(recovered).assertTrue();
            await model.load();
            expect(model.state.task!.taskId).assertEqual(taskId);
            expect(model.state.task!.reason).assertEqual('server_restarted');
            expect(model.state.replyPreviews.length).assertEqual(0);
            expect(isActiveTask(model.state.task)).assertFalse();
            const savedIds = model.state.messages.map((message) => message.messageId);
            const delegator = abilityDelegatorRegistry.getAbilityDelegator();
            const ability = await delegator.getCurrentTopAbility();
            await ability.context.terminateSelf();
            await tick(600);
            await delegator.startAbility({
              bundleName: 'com.example.studyagent',
              abilityName: 'EntryAbility',
            });
            await tick(600);
            const reopened = getChatViewModel();
            await waitUntil(() => reopened.state.initialized, 'reopened ability snapshot');
            expect(reopened.state.task!.taskId).assertEqual(taskId);
            expect(reopened.state.replyPreviews.length).assertEqual(0);
            expect(
              savedIds.every((id) =>
                reopened.state.messages.some((message) => message.messageId === id),
              ),
            ).assertTrue();
            console.info('STREAMING_REAL_RESTART_PASS');
          } finally {
            api.close();
          }
        });
      }
    }
  });
}
