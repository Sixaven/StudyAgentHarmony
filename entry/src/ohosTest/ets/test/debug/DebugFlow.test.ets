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
      await (await driver.findComponent(ON.id('chat-draft'))).inputText('调试打开期间保留草稿');
      await (await driver.findComponent(ON.id('debug-button'))).click();
      await driver.delayMs(500);
      await driver.delayMs(500);
      const row = await driver.findComponent(ON.id('debug-entry-environment'));
      const bounds = await row.getBounds();
      expect(bounds.top > 800).assertTrue();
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
      await (
        await driver.findComponent(ON.id('debug-list-scroll'))
      ).scrollSearch(ON.text('知识资料、来源、采集记录和配置会保留。'));
      await driver.assertComponentExist(ON.text('知识资料、来源、采集记录和配置会保留。'));
      await (
        await driver.findComponent(ON.id('debug-list-scroll'))
      ).scrollSearch(ON.id('debug-reset-cancel'));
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
      await (
        await driver.findComponent(ON.id('debug-list-scroll'))
      ).scrollSearch(ON.id('debug-reset-confirm'));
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
