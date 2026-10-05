import { DevicePendingRequestStore } from '../../../../main/ets/chat/recovery/DevicePendingRequestStore';
import { util } from '@kit.ArkTS';
import { describe, it, expect } from '@ohos/hypium';
import { Driver, ON } from '@ohos.UiTest';
import { abilityDelegatorRegistry } from '@kit.TestKit';
import { UIAbility } from '@kit.AbilityKit';
import { ChatApi } from '../../../../main/ets/chat/transport/ChatApi';
import { HttpReply } from '../../../../main/ets/chat/transport/RcpTransport';
import { ChatViewModel } from '../../../../main/ets/chat/state/ChatViewModel';
import { DeviceResetJournal } from '../../../../main/ets/debug/recovery/DeviceResetJournal';
import { ResetController } from '../../../../main/ets/debug/features/reset/ResetController';
import { RcpTransport } from '../../../../main/ets/chat/transport/RcpTransport';
import { chatConfiguration } from '../../../../main/ets/chat/bootstrap/ChatConfig';
import { DebugApi } from '../../../../main/ets/debug/transport/DebugApi';
import { TaskSnapshot } from '../../../../main/ets/chat/contracts/ChatTask';
class LostResetTransport extends RcpTransport {
  posts: number = 0;
  async request(method: 'GET' | 'POST', path: string, body?: string): Promise<HttpReply> {
    const response = await super.request(method, path, body);
    if (method === 'POST' && path === '/debug/reset-learning') {
      this.posts++;
      if (this.posts === 1) {
        throw new Error('验收注入：真实提交后丢响应');
      }
    }
    return response;
  }
}
class FailingDeviceJournal extends DeviceResetJournal {
  failClear: boolean = true;
  clear(): void {
    if (this.failClear) {
      throw new Error('验收注入：本地清理失败');
    }
    super.clear();
  }
}
async function waitTask(api: ChatApi, id: string, driver: Driver): Promise<TaskSnapshot> {
  for (let attempt = 0; attempt < 100; attempt++) {
    const task = await api.getTask(id);
    if (task.status !== 'running' && task.status !== 'stopping') {
      expect(task.status).assertEqual('completed');
      return task;
    }
    await driver.delayMs(200);
  }
  throw new Error('隔离后端任务未在期限内完成');
}
export default function debugResetRealTest() {
  describe('DebugResetReal', () => {
    let observedAbility: UIAbility | null = null;
    const parameters = abilityDelegatorRegistry.getArguments().parameters;
    if (parameters['-s debugReal'] !== 'true') {
      return;
    }
    it('learnsResetsThroughPageAndLearnsAgainOnIsolatedBackend', 0, async () => {
      expect(chatConfiguration.mode).assertEqual('real');
      // The opt-in runner owns this port and a temporary SQLite directory.
      expect(chatConfiguration.baseUrl.includes(':3187/')).assertTrue();
      const transport = new RcpTransport(chatConfiguration);
      const api = new ChatApi(transport);
      const debug = new DebugApi(transport);
      const driver = Driver.create();
      try {
        const environment = await debug.environment();
        expect(environment.serviceMode).assertEqual('script');
        const initial = await api.loadChat();
        const texts: string[] = ['学习 Agent', '回答：Runtime 执行受控工具', '继续'];
        for (let index = 0; index < texts.length; index++) {
          const accepted = await api.send({
            requestId: util.generateRandomUUID(true),
            expectedChatId: initial.chatId,
            text: texts[index],
          });
          await waitTask(api, accepted.task.taskId, driver);
        }
        const context = await debug.learningContext();
        expect(context.learning !== null).assertTrue();
        expect(context.learning?.mastery !== null).assertTrue();
        expect(context.learning?.pendingReview !== null).assertTrue();
        const delegator = abilityDelegatorRegistry.getAbilityDelegator();
        const monitor: abilityDelegatorRegistry.AbilityMonitor = { abilityName: 'EntryAbility' };
        await delegator.addAbilityMonitor(monitor);
        await delegator.startAbility({
          bundleName: 'com.example.studyagent',
          abilityName: 'EntryAbility',
        });
        observedAbility = await delegator.waitAbilityMonitor(monitor, 5000);
        await delegator.removeAbilityMonitor(monitor);
        await driver.delayMs(1500);
        await (await driver.findComponent(ON.id('chat-draft'))).inputText('必须清空的真实草稿');
        await (await driver.findComponent(ON.id('debug-button'))).click();
        await driver.delayMs(500);
        await (await driver.findComponent(ON.id('debug-entry-environment'))).click();
        await driver.delayMs(700);
        await driver.assertComponentExist(ON.text('通信：真实 HTTP'));
        await (await driver.findComponent(ON.text('返回'))).click();
        await driver.delayMs(500);
        await (await driver.findComponent(ON.id('debug-entry-reset-learning'))).click();
        await driver.delayMs(500);
        await (
          await driver.findComponent(ON.id('debug-list-scroll'))
        ).scrollSearch(ON.id('debug-reset-confirm'));
        await (await driver.findComponent(ON.id('debug-reset-confirm'))).click();
        await driver.delayMs(1500);
        const after = await api.loadChat();
        expect(after.chatId === initial.chatId).assertFalse();
        expect(after.messages.length).assertEqual(0);
        expect(after.activeTask).assertEqual(null);
        expect((await debug.learningContext()).learning).assertEqual(null);
        expect(await (await driver.findComponent(ON.id('chat-draft'))).getText()).assertEqual('');
        await driver.pressHome();
        await abilityDelegatorRegistry.getAbilityDelegator().startAbility({
          bundleName: 'com.example.studyagent',
          abilityName: 'EntryAbility',
        });
        await driver.delayMs(1000);
        await (await driver.findComponent(ON.id('chat-draft'))).inputText('学习 Agent');
        await (await driver.findComponent(ON.id('chat-send'))).click();
        await driver.delayMs(1200);
        const again = await api.loadChat();
        expect(again.chatId).assertEqual(after.chatId);
        expect(
          again.messages.some(
            (message) => message.role === 'user' && message.content === '学习 Agent',
          ),
        ).assertTrue();
      } finally {
        api.close();
      }
    });
    it('readsRealTraceAndCopiesSelectedModelSnapshotThroughPage', 0, async () => {
      const transport = new RcpTransport(chatConfiguration);
      const api = new ChatApi(transport);
      const debug = new DebugApi(transport);
      const driver = Driver.create();
      try {
        const current = await api.loadChat();
        if (current.latestTask !== null) {
          await waitTask(api, current.latestTask.taskId, driver);
        }
        const latest = await debug.latestTask();
        expect(latest.task !== null).assertTrue();
        expect(latest.modelCalls.length > 0).assertTrue();
        if (latest.task === null || latest.modelCalls.length === 0) {
          throw new Error('缺少实际执行记录');
        }
        expect((await debug.events(latest.task.taskId)).events.length > 0).assertTrue();
        const call = latest.modelCalls[0];
        expect((await debug.modelCall(latest.task.taskId, call.callId)).taskId).assertEqual(
          latest.task.taskId,
        );
        await (await driver.findComponent(ON.id('debug-button'))).click();
        await driver.delayMs(500);
        await (await driver.findComponent(ON.id('debug-entry-learning-context'))).click();
        await driver.delayMs(1000);
        const scroll = await driver.findComponent(ON.id('debug-learning-scroll'));
        await (
          await scroll.scrollSearch(ON.text(call.stage + ' / ' + call.round + ' · ' + call.callId))
        ).click();
        await driver.delayMs(500);
        await (await scroll.scrollSearch(ON.text('复制输入与调用快照'))).click();
        await scroll.scrollSearch(ON.text('已复制脱敏快照；未知用量未作估算。'));
        await driver.assertComponentExist(ON.text('已复制脱敏快照；未知用量未作估算。'));
        await (await driver.findComponent(ON.text('返回'))).click();
        await driver.delayMs(500);
        await (await driver.findComponent(ON.text('关闭'))).click();
        await driver.delayMs(500);
      } finally {
        api.close();
      }
    });
    it('recoversLostRealResponseFromDeviceJournalAndOnlyRetriesLocalCleanup', 0, async () => {
      const ability = observedAbility;
      if (ability === null) {
        throw new Error('缺少实际设备 Ability 上下文');
      }
      const driver = Driver.create();
      await driver.pressHome();
      await driver.delayMs(500);
      const transport = new LostResetTransport(chatConfiguration);
      const api = new ChatApi(transport);
      const debug = new DebugApi(transport);
      const journal = new DeviceResetJournal(ability.context);
      const chat = new ChatViewModel(api);
      let controller: ResetController | null = null;
      let recoveredChat: ChatViewModel | null = null;
      try {
        await chat.load();
        const oldId = chat.state.chatId;
        const resetId = util.generateRandomUUID(true);
        controller = new ResetController(
          debug,
          chat,
          journal,
          chatConfiguration.baseUrl,
          () => resetId,
        );
        await controller.confirm();
        expect(chat.state.resetBarrier).assertTrue();
        expect(journal.read()?.requestId).assertEqual(resetId);
        const after = await api.loadChat();
        expect(after.chatId === oldId).assertFalse();
        controller.dispose();
        chat.dispose();
        const reloadedJournal = new FailingDeviceJournal(ability.context);
        recoveredChat = new ChatViewModel(api);
        controller = new ResetController(
          debug,
          recoveredChat,
          reloadedJournal,
          chatConfiguration.baseUrl,
        );
        await controller.recover();
        expect(controller.state.phase).assertEqual('local_cleanup');
        expect(recoveredChat.state.resetBarrier).assertTrue();
        expect(transport.posts).assertEqual(1);
        expect(reloadedJournal.read()?.requestId).assertEqual(resetId);
        reloadedJournal.failClear = false;
        await controller.reconcile();
        expect(transport.posts).assertEqual(1);
        expect(reloadedJournal.read()).assertEqual(null);
        expect(recoveredChat.state.resetBarrier).assertFalse();
        expect(recoveredChat.state.chatId).assertEqual(after.chatId);
        if (oldId === null) {
          throw new Error('缺少重置前聊天身份');
        }
        const oldPending = new DevicePendingRequestStore(
          ability.context,
          chatConfiguration.baseUrl,
        );
        oldPending.save({
          kind: 'send',
          requestId: util.generateRandomUUID(true),
          expectedChatId: oldId,
          text: '重开后禁止重放的旧发送',
          taskId: '',
        });
        journal.save({
          endpoint: chatConfiguration.baseUrl,
          requestId: resetId,
          expectedChatId: oldId,
        });
        await ability.context.terminateSelf();
        await driver.delayMs(700);
        await abilityDelegatorRegistry.getAbilityDelegator().startAbility({
          bundleName: 'com.example.studyagent',
          abilityName: 'EntryAbility',
        });
        await driver.delayMs(1200);
        expect(journal.read()).assertEqual(null);
        expect(oldPending.read()).assertEqual(null);
        const restored = await api.loadChat();
        expect(restored.chatId).assertEqual(after.chatId);
        expect(restored.messages.length).assertEqual(0);
        await (await driver.findComponent(ON.id('chat-draft'))).inputText('学习 Agent');
        expect(await (await driver.findComponent(ON.id('chat-send'))).isEnabled()).assertTrue();
      } finally {
        controller?.dispose();
        chat.dispose();
        recoveredChat?.dispose();
        api.close();
      }
    });
  });
}
