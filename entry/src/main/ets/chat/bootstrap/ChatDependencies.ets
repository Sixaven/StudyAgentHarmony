import { common } from '@kit.AbilityKit';
import { ChatService } from '../contracts/ChatService';
import { FakeChatService, FakeScenario } from '../demo/FakeChatService';
import { ReplyScenario } from '../demo/FakeReplies';
import { ChatViewModel } from '../state/ChatViewModel';
import { chatConfiguration, ChatConfiguration } from './ChatConfig';
import { ChatApi } from '../transport/ChatApi';
import { ChatTransport, RcpTransport } from '../transport/RcpTransport';
import { PendingRequestStore, MemoryPendingRequestStore } from '../recovery/PendingRequestStore';
import { DevicePendingRequestStore } from '../recovery/DevicePendingRequestStore';

let model: ChatViewModel | null = null;
let transport: RcpTransport | null = null;
let fakeService: FakeChatService | null = null;
let attached = false;
let foreground = false;
let observing = false;
let recoveryReady = false;

// Explicit development selection. It is consumed only when configuration.mode is fake.
export const fakePresentationScenario: ReplyScenario = 'streaming_multiple';

export function createChatViewModel(
  scenario: FakeScenario = 'ready',
  config: ChatConfiguration = chatConfiguration,
  store: PendingRequestStore = new MemoryPendingRequestStore(),
  replyScenario: ReplyScenario = 'normal',
): ChatViewModel {
  let service: ChatService;
  if (config.mode === 'real') {
    fakeService = null;
    transport = new RcpTransport(config);
    service = new ChatApi(transport);
  } else {
    fakeService = new FakeChatService(scenario);
    fakeService.replyScenario = replyScenario;
    service = fakeService;
  }
  return new ChatViewModel(service, store);
}

export function initializeChat(context: common.UIAbilityContext): void {
  if (model !== null) {
    return;
  }
  let store: PendingRequestStore = new MemoryPendingRequestStore();
  if (chatConfiguration.mode === 'real') {
    store = new DevicePendingRequestStore(context, chatConfiguration.baseUrl);
  }
  model = createChatViewModel('ready', chatConfiguration, store, fakePresentationScenario);
}

export function getFakeChatService(): FakeChatService | null {
  return fakeService;
}

export function getChatViewModel(): ChatViewModel {
  if (model === null) {
    throw new Error('聊天依赖尚未初始化。');
  }
  return model;
}

function updateObservation(): void {
  const visible = attached && foreground && recoveryReady;
  if (visible === observing) {
    return;
  }
  observing = visible;
  if (visible) {
    model?.load();
  } else {
    model?.dispose();
  }
}

export function attachChatPage(): void {
  attached = true;
  updateObservation();
}

export function detachChatPage(): void {
  attached = false;
  updateObservation();
}

export function setChatForeground(value: boolean): void {
  foreground = value;
  updateObservation();
}

export function destroyChat(): void {
  model?.dispose();
  transport?.close();
  model = null;
  transport = null;
  fakeService = null;
  attached = false;
  foreground = false;
  observing = false;
  recoveryReady = false;
}

export function getChatTransport(): ChatTransport {
  if (transport === null) {
    throw new Error('真实聊天通信尚未初始化。');
  }
  return transport;
}

export function setChatRecoveryReady(value: boolean): void {
  recoveryReady = value;
  updateObservation();
}
