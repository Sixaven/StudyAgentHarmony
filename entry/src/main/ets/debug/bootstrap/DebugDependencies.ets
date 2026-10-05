import { chatConfiguration } from '../../chat/bootstrap/ChatConfig';
import { getChatTransport, getFakeChatService } from '../../chat/bootstrap/ChatDependencies';
import { DebugService } from '../contracts/DebugService';
import { DebugApi } from '../transport/DebugApi';
import { FakeDebugService } from '../demo/FakeDebugService';
import { DebugViewModel } from '../state/DebugViewModel';
let service: DebugService | null = null;
let model: DebugViewModel | null = null;
export function initializeDebug(): void {
  if (model !== null) {
    return;
  }
  if (chatConfiguration.mode === 'real') {
    service = new DebugApi(getChatTransport());
  } else {
    const chat = getFakeChatService();
    if (chat === null) {
      throw new Error('模拟聊天尚未初始化。');
    }
    service = new FakeDebugService(chat);
  }
  model = new DebugViewModel();
}
export function getDebugService(): DebugService {
  if (service === null) {
    throw new Error('调试依赖尚未初始化。');
  }
  return service;
}
export function getDebugViewModel(): DebugViewModel {
  if (model === null) {
    throw new Error('调试依赖尚未初始化。');
  }
  return model;
}
export function setDebugForeground(value: boolean): void {
  if (!value) {
    model?.invalidate();
  }
}
export function destroyDebug(): void {
  model?.close();
  model = null;
  service = null;
}
