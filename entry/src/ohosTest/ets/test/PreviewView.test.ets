import { afterEach, beforeEach, describe, expect, it } from '@ohos/hypium';
import { Driver, ON } from '@ohos.UiTest';
import { abilityDelegatorRegistry } from '@kit.TestKit';
import { chatConfiguration } from '../../../main/ets/chat/bootstrap/ChatConfig';
import { getChatViewModel, getFakeChatService } from '../../../main/ets/chat/bootstrap/ChatDependencies';
import { FakeChatService } from '../../../main/ets/chat/demo/FakeChatService';
import { ReplyScenario } from '../../../main/ets/chat/demo/FakeReplies';
import { isActiveTask } from '../../../main/ets/chat/contracts/ChatTask';
import { parseMarkdown } from '../../../main/ets/chat/content/MarkdownParser';
import { formalReplyKey, previewReplyKey } from '../../../main/ets/chat/preview/ReplyPresentationState';

async function waitForDisplay(): Promise<void> {
  await new Promise<void>((resolve) => {
    setTimeout(() => resolve(), 200);
  });
}
async function componentCount(driver: Driver, id: string): Promise<number> {
  const components = await driver.findComponents(ON.id(id));
  if (components === null || components === undefined) {
    return 0;
  }
  return components.length;
}

async function readingAnchor(driver: Driver, top: number, bottom: number): Promise<string> {
  const rows = await driver.findComponents(ON.type('Row'));
  if (rows !== null && rows !== undefined) {
    for (const row of rows) {
      const id = await row.getId();
      if (id.startsWith('chat-message-') && id !== 'chat-message-list') {
        const bounds = await row.getBounds();
        if (bounds.bottom > top + 20 && bounds.top < bottom - 20) {
          return id;
        }
      }
    }
  }
  throw new Error('A saved message must be visible while reading history.');
}

async function finishScenario(): Promise<void> {
  const service = getFakeChatService();
  if (service === null) {
    return;
  }
  const model = getChatViewModel();
  // Hypium skips afterEach after a thrown error, so beforeEach also uses this bounded cleanup.
  for (let step = 0; step < 16 && isActiveTask(model.state.task); step++) {
    service.advance();
    await waitForDisplay();
  }
  expect(isActiveTask(model.state.task)).assertFalse();
  model.setDraft('');
  await waitForDisplay();
}

async function beginPreview(driver: Driver, scenario: ReplyScenario): Promise<FakeChatService> {
  const delegator = abilityDelegatorRegistry.getAbilityDelegator();
  await delegator.startAbility({ bundleName: 'com.example.studyagent', abilityName: 'EntryAbility' });
  await driver.delayMs(300);
  const service = getFakeChatService();
  if (service === null) {
    throw new Error('PreviewView requires an explicitly configured fake service.');
  }
  service.autoAdvance = false;
  service.replyScenario = scenario;
  const latest = await driver.findComponent(ON.id('chat-latest'));
  if (latest !== null && latest !== undefined) {
    await latest.click();
    await waitForDisplay();
  }
  const input = await driver.findComponent(ON.id('chat-draft'));
  await input.click();
  await input.inputText('流式展示检查');
  await (await driver.findComponent(ON.id('chat-send'))).click();
  await waitForDisplay();
  await driver.pressBack();
  return service;
}

export default function previewViewTest() {
  describe('PreviewView', () => {
    const parameters = abilityDelegatorRegistry.getArguments().parameters;
    const requested = parameters['-s previewMock'] === 'true';
    if (chatConfiguration.mode === 'fake' && requested) {
      beforeEach(finishScenario);
      afterEach(finishScenario);

      it('rendersBeforeSavingAndTransfersExpandedCodeToTheFormalReply', 0, async () => {
        const driver = Driver.create();
        const service = await beginPreview(driver, 'streaming_multiple');
        const model = getChatViewModel();
        const taskId = model.state.task!.taskId;
        const firstDraft = taskId + '-draft-1';
        const secondDraft = taskId + '-draft-2';
        service.advance();
        service.advance();
        service.advance();
        await waitForDisplay();
        expect(model.state.task!.savedMessages.length).assertEqual(1);
        await driver.assertComponentExist(ON.id('chat-preview-' + firstDraft));
        await driver.assertComponentExist(ON.id('chat-preview-' + secondDraft));
        service.advance();
        service.advance();
        await waitForDisplay();
        expect(await componentCount(driver, 'chat-latest')).assertEqual(0);
        const codeIndex = parseMarkdown(model.state.replyPreviews[0].text)
          .findIndex((block) => block.kind === 'code').toString();
        const list = await driver.findComponent(ON.id('chat-message-list'));
        const previewToggleId = 'chat-code-toggle-' + previewReplyKey(taskId, firstDraft) + ':' + codeIndex;
        await (await list.scrollSearch(ON.id(previewToggleId))).click();
        await driver.delayMs(100);
        expect(await (await driver.findComponent(ON.id(previewToggleId))).getText()).assertEqual('收起代码');
        service.advance();
        await waitForDisplay();
        expect(await componentCount(driver, 'chat-preview-' + firstDraft)).assertEqual(0);
        const saved = model.state.messages.find((message) => message.messageId === taskId + '-reply')!;
        const formalToggleId = 'chat-code-toggle-' + formalReplyKey(saved.messageId) + ':' + codeIndex;
        const formalToggle = await list.scrollSearch(ON.id(formalToggleId));
        expect(await formalToggle.getText()).assertEqual('收起代码');
        expect(saved.citations.length).assertEqual(2);
        expect(model.state.replyPreviews.length).assertEqual(1);
        service.advance();
        service.advance();
        await waitForDisplay();
        expect(model.state.replyPreviews.length).assertEqual(0);
        expect(model.state.messages.filter((message) => message.messageId === saved.messageId).length)
          .assertEqual(1);
        expect(model.state.task!.status).assertEqual('completed');
      });

      it('keepsTheReadingAnchorThroughGrowthPaginationAndKeyboardResize', 0, async () => {
        const driver = Driver.create();
        const service = await beginPreview(driver, 'streaming');
        const model = getChatViewModel();
        service.advance();
        service.advance();
        service.advance();
        await waitForDisplay();
        const list = await driver.findComponent(ON.id('chat-message-list'));
        const listBounds = await list.getBounds();
        const horizontalCenter = Math.round((listBounds.left + listBounds.right) / 2);
        // A real gesture establishes reading intent before paging; layout changes cannot do so.
        // Bound gestures so automation cannot leave an unfinished scroll operation running.
        for (let swipe = 0; swipe < 2; swipe++) {
          await driver.swipe(horizontalCenter, Math.round(listBounds.top + 80),
            horizontalCenter, Math.round(listBounds.bottom - 80), 1200);
          await waitForDisplay();
        }
        await driver.assertComponentExist(ON.id('chat-latest'));
        const anchorId = await readingAnchor(driver, listBounds.top, listBounds.bottom);
        const beforePaging = await (await driver.findComponent(ON.id(anchorId))).getBounds();
        await model.loadOlder();
        await waitForDisplay();
        expect(model.state.messages.filter((message) => message.messageId === 'demo-legacy').length)
          .assertEqual(1);
        expect(model.state.olderCursor).assertEqual(null);
        const anchor = await driver.findComponent(ON.id(anchorId));
        const before = await anchor.getBounds();
        expect(Math.abs(beforePaging.top - before.top) < 3).assertTrue();
        const preview = model.state.replyPreviews[0];
        service.publishPreview(preview.draftId, preview.text + '\n\n' + '更多生成中的正文。'.repeat(80));
        await waitForDisplay();
        const after = await (await driver.findComponent(ON.id(anchorId))).getBounds();
        expect(Math.abs(before.top - after.top) < 3).assertTrue();
        const beforeKeyboard = await list.getBounds();
        const input = await driver.findComponent(ON.id('chat-draft'));
        await input.click();
        await input.inputText('生成期间保留的草稿');
        await driver.delayMs(500);
        const keyboardViewport = await list.getBounds();
        expect(beforeKeyboard.bottom - beforeKeyboard.top >
          keyboardViewport.bottom - keyboardViewport.top + 100).assertTrue();
        await driver.assertComponentExist(ON.id('chat-latest'));
        expect(model.state.draft).assertEqual('生成期间保留的草稿');
        const withKeyboard = await (await driver.findComponent(ON.id(anchorId))).getBounds();
        expect(Math.abs(after.top - withKeyboard.top) < 3).assertTrue();
        await driver.pressBack();
        await waitForDisplay();
        await (await driver.findComponent(ON.id('chat-latest'))).click();
        await waitForDisplay();
        await driver.assertComponentExist(ON.id('chat-preview-' + preview.draftId));
        service.publishPreview(preview.draftId, model.state.replyPreviews[0].text + '\n\n继续累计输出。');
        await waitForDisplay();
        expect(await componentCount(driver, 'chat-latest')).assertEqual(0);
        service.advance();
        service.advance();
        await waitForDisplay();
        expect(model.state.replyPreviews.length).assertEqual(0);
      });

      it('removesADiscardedBubbleAndDisplaysTheReplacementOnlyOnce', 0, async () => {
        const driver = Driver.create();
        const service = await beginPreview(driver, 'streaming_discarded');
        const model = getChatViewModel();
        const taskId = model.state.task!.taskId;
        service.advance();
        service.advance();
        await waitForDisplay();
        await driver.assertComponentExist(ON.id('chat-preview-' + taskId + '-draft-1'));
        service.advance();
        await waitForDisplay();
        expect(await componentCount(driver, 'chat-preview-' + taskId + '-draft-1'))
          .assertEqual(0);
        service.advance();
        await waitForDisplay();
        await driver.assertComponentExist(ON.id('chat-preview-' + taskId + '-draft-2'));
        service.advance();
        service.advance();
        service.advance();
        await waitForDisplay();
        expect(model.state.replyPreviews.length).assertEqual(0);
        expect(model.state.messages.filter((message) => message.messageId === taskId + '-reply').length)
          .assertEqual(1);
        const list = await driver.findComponent(ON.id('chat-message-list'));
        const source = await list.scrollSearch(ON.id('chat-source-' + taskId + '-reply'));
        expect(await source.getText()).assertEqual('查看来源 · 2');
      });
    }
  });
}
