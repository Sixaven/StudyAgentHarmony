import { common } from '@kit.AbilityKit';
import { util } from '@kit.ArkTS';
import { getChatViewModel, setChatRecoveryReady } from '../../chat/bootstrap/ChatDependencies';
import { ResetController } from '../features/reset/ResetController';
import { ResetJournal, MemoryResetJournal } from '../recovery/ResetJournal';
import { DeviceResetJournal } from '../recovery/DeviceResetJournal';
import { EnvironmentViewModel } from '../features/environment/EnvironmentViewModel';
import { ExecutionViewModel } from '../features/execution/ExecutionViewModel';
import { LearningContextViewModel } from '../features/learning-context/LearningContextViewModel';
import { ModelCallViewModel } from '../features/learning-context/ModelCallViewModel';
import { chatConfiguration } from '../../chat/bootstrap/ChatConfig';
import { getChatTransport, getFakeChatService } from '../../chat/bootstrap/ChatDependencies';
import { DebugService } from '../contracts/DebugService';
import { DebugApi } from '../transport/DebugApi';
import { FakeDebugService } from '../demo/FakeDebugService';
import { DebugViewModel } from '../state/DebugViewModel';
let service: DebugService | null = null;
let model: DebugViewModel | null = null;
export interface DebugFeatureModels {
  environment: EnvironmentViewModel;
  execution: ExecutionViewModel;
  learning: LearningContextViewModel;
  calls: ModelCallViewModel;
}
let features: DebugFeatureModels | null = null;
let reset: ResetController | null = null;
let unsubscribeIdentity: (() => void) | null = null;
export function initializeDebug(context: common.UIAbilityContext): void {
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
  const current = model;
  features = {
    environment: new EnvironmentViewModel(service, chatConfiguration, (data) => {
      current.state.capabilities = data?.capabilities ?? null;
      current.state.environmentSummary =
        data === null ? '未检查或不可用' : data.serviceMode + ' / ' + (data.engine ?? '无执行器');
    }),
    execution: new ExecutionViewModel(service, () => getChatViewModel().state.chatId),
    learning: new LearningContextViewModel(service, () => getChatViewModel().state.chatId),
    calls: new ModelCallViewModel(service, () => getChatViewModel().state.chatId),
  };
  const reads = features;
  model.setEnvironmentCheck(() => { reads.environment.refresh(); });
  unsubscribeIdentity = getChatViewModel().onChatIdentityChange((previous) => {
    if (previous !== null) {
      reads.execution.clear();
      reads.learning.clear();
      reads.calls.clear();
      current.clearForReset();
    }
  });
  const journal: ResetJournal =
    chatConfiguration.mode === 'real' ? new DeviceResetJournal(context) : new MemoryResetJournal();
  const endpoint = chatConfiguration.mode === 'real' ? chatConfiguration.baseUrl : 'fake';
  reset = new ResetController(
    service,
    getChatViewModel(),
    journal,
    endpoint,
    () => util.generateRandomUUID(true),
    () => {
      reads.execution.clear();
      reads.learning.clear();
      reads.calls.clear();
      current.clearForReset();
    },
    () => {
      setChatRecoveryReady(false);
      current.invalidate();
    },
    () => {
      if (model === current) {
        setChatRecoveryReady(true);
      }
    },
  );
  reset.recover().then((ready: boolean) => {
    if (ready && model === current) {
      setChatRecoveryReady(true);
    }
  });
  model.onInvalidate(() => {
    reads.environment.invalidate();
    reads.execution.invalidate();
    reads.learning.invalidate();
    reads.calls.invalidate();
    current.state.executionSummary =
      reads.execution.state.read === null
        ? '尚未读取'
        : (reads.execution.state.read.task?.status ?? '无任务');
    current.state.learningSummary =
      reads.learning.state.data === null
        ? '尚未读取'
        : (reads.learning.state.data.learning?.session.topicName ?? '无当前会话');
  });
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
  reset?.setForeground(value);
  if (value && getChatViewModel().state.resetBarrier) {
    return;
  }
  if (!value) {
    model?.invalidate();
    return;
  }
  if (features === null || model === null) {
    return;
  }
  if (model.state.sheetVisible || model.state.detail === 'environment') {
    features.environment.refresh();
  } else if (model.state.detail === 'execution') {
    features.execution.refresh();
  } else if (model.state.detail === 'learning-context') {
    features.learning.refresh();
    features.calls.refresh();
  }
}
export function destroyDebug(): void {
  unsubscribeIdentity?.();
  unsubscribeIdentity = null;
  reset?.dispose();
  reset = null;
  features?.environment.clear();
  features?.execution.clear();
  features?.learning.clear();
  features?.calls.clear();
  model?.close();
  features = null;
  model = null;
  service = null;
}

export function getDebugFeatureModels(): DebugFeatureModels {
  if (features === null) {
    throw new Error('调试详情尚未初始化。');
  }
  return features;
}
export function showDebugModelCall(taskId: string, callId: string): void {
  const current = getDebugViewModel();
  current.openRelatedDetail('learning-context', 'execution');
  getDebugFeatureModels().calls.select(taskId, callId);
}

export function getResetController(): ResetController {
  if (reset === null) {
    throw new Error('重置协调器尚未初始化。');
  }
  return reset;
}
