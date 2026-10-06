import { describe, it, expect } from '@ohos/hypium';
import { Driver, ON } from '@ohos.UiTest';
import { abilityDelegatorRegistry } from '@kit.TestKit';
import { chatConfiguration } from '../../../../main/ets/chat/bootstrap/ChatConfig';
export default function debugFlowTest() {
  describe('DebugFlow', () => {
    const parameters = abilityDelegatorRegistry.getArguments().parameters;
    if (parameters['-s debugMock'] !== 'true') {
      return;
    }
    it('opensHalfSheetAndEnvironmentWithoutLosingDraft', 0, async () => {
      expect(chatConfiguration.mode).assertEqual('fake');
      await abilityDelegatorRegistry.getAbilityDelegator().startAbility({
        bundleName: 'com.example.studyagent',
        abilityName: 'EntryAbility',
      });
      const driver = Driver.create();
      await driver.delayMs(1500);
      const before = await (await driver.findComponent(ON.id('debug-button'))).getBounds();
      await driver.swipe((before.left + before.right) / 2, (before.top + before.bottom) / 2,
        80, 250, 600);
      await driver.delayMs(300);
      const moved = await (await driver.findComponent(ON.id('debug-button'))).getBounds();
      expect(moved.left < before.left).assertTrue();
      expect(await driver.findComponent(ON.id('debug-entry-environment'))).assertEqual(null);
      await (await driver.findComponent(ON.id('chat-draft'))).inputText('调试打开期间保留草稿');
      await driver.delayMs(500);
      const visible = await (await driver.findComponent(ON.id('debug-button'))).getBounds();
      expect(visible.top >= 0).assertTrue();
      expect(visible.bottom <= (await (await driver.findComponent(ON.id('chat-draft'))).getBounds()).top).assertTrue();
      await (await driver.findComponent(ON.id('debug-button'))).click();
      await driver.delayMs(500);
      await driver.delayMs(500);
      const row = await driver.findComponent(ON.id('debug-entry-environment'));
      const bounds = await row.getBounds();
      expect(bounds.top > 800).assertTrue();
      expect(await (await driver.findComponent(ON.id('debug-entry-reset-learning'))).isEnabled()).assertTrue();
      await row.click();
      await driver.delayMs(500);
      await driver.assertComponentExist(ON.text('通信：模拟服务'));
      await driver.assertComponentExist(ON.text('服务模式：script'));
      await (await driver.findComponent(ON.text('返回'))).click();
      await driver.assertComponentExist(ON.id('debug-entry-reset-learning'));
      await (await driver.findComponent(ON.text('关闭'))).click();
      await driver.delayMs(700);
      expect(await (await driver.findComponent(ON.id('chat-draft'))).getText()).assertEqual(
        '调试打开期间保留草稿',
      );
    });
    it('cancelDoesNotClearAndConfirmedResetClearsTheActualPage', 0, async () => {
      const driver = Driver.create();
      await driver.delayMs(700);
      await (await driver.findComponent(ON.id('debug-button'))).click();
      await driver.delayMs(500);
      const resetRow = await driver.findComponent(ON.id('debug-entry-reset-learning'));
      expect(await resetRow.isEnabled()).assertTrue();
      await resetRow.click();
      await driver.delayMs(500);
      const dialog = await (await driver.findComponent(ON.id('debug-reset-dialog'))).getBounds();
      const display = await driver.getDisplaySize();
      expect(Math.abs((dialog.top + dialog.bottom) / 2 - display.y / 2) < 100).assertTrue();
      expect(dialog.top < display.y / 2 && dialog.bottom > display.y / 2).assertTrue();
      await driver.assertComponentExist(ON.text('知识资料、来源、采集记录和配置会保留。'));
      await driver.pressBack();
      await driver.delayMs(300);
      expect(await driver.findComponent(ON.id('debug-reset-dialog'))).assertEqual(null);
      await (await driver.findComponent(ON.id('debug-entry-reset-learning'))).click();
      await driver.delayMs(300);

      await (await driver.findComponent(ON.id('debug-reset-cancel'))).click();
      await (await driver.findComponent(ON.text('关闭'))).click();
      await driver.delayMs(700);
      expect(await (await driver.findComponent(ON.id('chat-draft'))).getText()).assertEqual(
        '调试打开期间保留草稿',
      );
      await (await driver.findComponent(ON.id('debug-button'))).click();
      await driver.delayMs(500);
      const resetRowAgain = await driver.findComponent(ON.id('debug-entry-reset-learning'));
      expect(await resetRowAgain.isEnabled()).assertTrue();
      await resetRowAgain.click();
      await driver.delayMs(300);

      await (await driver.findComponent(ON.id('debug-reset-confirm'))).click();
      await driver.delayMs(1000);
      expect(await (await driver.findComponent(ON.id('chat-draft'))).getText()).assertEqual('');
      expect(await (await driver.findComponent(ON.id('chat-send'))).isEnabled()).assertFalse();
      await (await driver.findComponent(ON.id('chat-draft'))).inputText('重置后再次学习');
      expect(await (await driver.findComponent(ON.id('chat-send'))).isEnabled()).assertTrue();
    });
    it('keepsRunningChatAndSourcesSeparateFromDebugDetails', 0, async () => {
      const driver = Driver.create();
      await (await driver.findComponent(ON.id('chat-send'))).click();
      await (await driver.findComponent(ON.id('chat-draft'))).inputText('执行期间的新草稿');
      await (await driver.findComponent(ON.id('debug-button'))).click();
      await driver.delayMs(500);
      await (await driver.findComponent(ON.id('debug-entry-execution'))).click();
      await driver.delayMs(6000);
      await driver.assertComponentExist(ON.text('模拟调试数据'));
      await driver.pressBack();
      await driver.delayMs(500);
      await (await driver.findComponent(ON.text('关闭'))).click();
      await driver.delayMs(700);
      expect(await (await driver.findComponent(ON.id('chat-draft'))).getText()).assertEqual(
        '执行期间的新草稿',
      );
      const source = await driver.findComponent(ON.text('查看来源 · 2'));
      await source.click();
      await driver.delayMs(500);
      await driver.assertComponentExist(ON.text('消息来源'));
      await driver.pressBack();
      await driver.delayMs(500);
      await (await driver.findComponent(ON.id('debug-button'))).click();
      await driver.delayMs(500);
      await driver.assertComponentExist(ON.id('debug-entry-environment'));
      await driver.pressBack();
    });
  });
}
