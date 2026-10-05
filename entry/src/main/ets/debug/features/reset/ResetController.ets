import { util } from '@kit.ArkTS';
import { ChatViewModel } from '../../../chat/state/ChatViewModel';
import { DebugService, DebugServiceError } from '../../contracts/DebugService';
import { DebugResetRequest, DebugResetCompleted } from '../../contracts/DebugData';
import { ResetJournal, ResetIntent } from '../../recovery/ResetJournal';
import { readError, scopeError } from '../../state/DebugRead';
import { ResetState } from './ResetState';
export class ResetController {
  state: ResetState = new ResetState();
  private service: DebugService;
  private chat: ChatViewModel;
  private journal: ResetJournal;
  private endpoint: string;
  private nextId: () => string;
  private clearPresentation: () => void;
  private beginPresentation: () => void;
  private onReady: () => void;
  private intent: ResetIntent | null = null;
  private completed: DebugResetCompleted | null = null;
  private superseded: boolean = false;
  private visible: boolean = false;
  private foreground: boolean = false;
  private disposed: boolean = false;
  private timer: number = -1;
  private generation: number = 0;
  constructor(
    service: DebugService,
    chat: ChatViewModel,
    journal: ResetJournal,
    endpoint: string,
    nextId: () => string = () => util.generateRandomUUID(true),
    clearPresentation: () => void = () => {},
    beginPresentation: () => void = () => {},
    onReady: () => void = () => {},
  ) {
    this.service = service;
    this.chat = chat;
    this.journal = journal;
    this.endpoint = endpoint;
    this.nextId = nextId;
    this.clearPresentation = clearPresentation;
    this.beginPresentation = beginPresentation;
    this.onReady = onReady;
  }
  offerConfirmation(): void {
    if (!this.state.hasIntent && !this.state.busy && this.chat.state.chatId !== null) {
      this.state.confirmationVisible = true;
    }
  }
  cancelConfirmation(): void {
    this.state.confirmationVisible = false;
  }
  private suspend(intent: ResetIntent): void {
    this.intent = intent;
    this.state.hasIntent = true;
    this.state.requestId = intent.requestId;
    this.chat.beginReset();
    this.beginPresentation();
  }
  async recover(): Promise<boolean> {
    if (this.disposed) {
      return false;
    }
    try {
      const intent = this.journal.read();
      if (intent === null) {
        return true;
      }
      this.suspend(intent);
      await this.reconcile();
      return !this.state.hasIntent;
    } catch {
      this.chat.beginReset();
      this.beginPresentation();
      this.state.hasIntent = true;
      this.state.phase = 'unconfirmed';
      this.state.notice = '无法读取重置记录，普通写入保持暂停。';
      return false;
    }
  }
  async confirm(): Promise<void> {
    if (this.state.busy || this.state.hasIntent || this.disposed) {
      return;
    }
    try {
      const previous = this.journal.read();
      if (previous !== null) {
        this.suspend(previous);
        await this.reconcile();
        return;
      }
    } catch {
      this.chat.beginReset();
      this.beginPresentation();
      this.state.hasIntent = true;
      this.state.phase = 'unconfirmed';
      this.state.notice = '无法读取重置记录，不能新建重置。';
      return;
    }
    const chatId = this.chat.state.chatId;
    if (chatId === null) {
      this.state.notice = '尚未确认当前聊天，不能新建重置。';
      return;
    }
    const intent: ResetIntent = {
      endpoint: this.endpoint,
      requestId: this.nextId(),
      expectedChatId: chatId,
    };
    try {
      this.journal.save(intent);
    } catch {
      this.state.notice = '无法保存重置记录，尚未请求后端。';
      return;
    }
    this.state.confirmationVisible = false;
    this.suspend(intent);
    this.state.busy = true;
    const generation = this.generation;
    try {
      await this.post(intent, generation);
    } catch (error) {
      this.unknown(error, generation);
    } finally {
      this.finishAttempt(generation);
    }
  }
  async reconcile(): Promise<void> {
    if (this.state.busy || this.disposed) {
      return;
    }
    this.stopTimer();
    this.state.busy = true;
    const generation = this.generation;
    try {
      const intent = this.intent ?? this.journal.read();
      if (intent === null) {
        this.state.notice = '未找到可核对的重置记录，请核查设备存储。';
        return;
      }
      if (this.intent === null) {
        this.suspend(intent);
      }
      if (intent.endpoint !== this.endpoint) {
        this.state.phase = 'unconfirmed';
        this.state.notice = '请恢复原服务地址后核对；旧请求不会发往新服务。';
        return;
      }
      if (this.completed !== null || this.superseded) {
        await this.finishLocal(intent, generation);
        return;
      }
      this.state.phase = 'checking';
      try {
        const receipt = await this.service.resetReceipt(intent.requestId, intent.expectedChatId);
        if (generation !== this.generation) {
          return;
        }
        if (receipt.status === 'running') {
          if (
            receipt.requestId !== intent.requestId ||
            receipt.expectedChatId !== intent.expectedChatId
          ) {
            throw scopeError();
          }
          this.state.phase = 'running';
          this.state.serverPhase = receipt.phase;
          this.state.notice =
            receipt.phase === 'stopping' ? '正在等待执行收尾…' : '正在清理学习数据…';
          return;
        }
        this.acceptCompleted(receipt, intent);
        await this.finishLocal(intent, generation);
      } catch (error) {
        if (generation !== this.generation) {
          return;
        }
        if (this.completed !== null || this.superseded) {
          throw error as Error;
        }
        if (error instanceof DebugServiceError && error.code === 'reset_receipt_not_found') {
          await this.post(intent, generation);
        } else {
          throw error as Error;
        }
      }
    } catch (error) {
      this.unknown(error, generation);
    } finally {
      this.finishAttempt(generation);
    }
  }
  private async post(intent: ResetIntent, generation: number): Promise<void> {
    this.state.phase = 'requesting';
    const request: DebugResetRequest = {
      requestId: intent.requestId,
      expectedChatId: intent.expectedChatId,
    };
    try {
      const result = await this.service.reset(request);
      if (generation !== this.generation) {
        return;
      }
      this.acceptCompleted(result, intent);
    } catch (error) {
      if (generation !== this.generation) {
        return;
      }
      if (error instanceof DebugServiceError && error.code === 'stale_chat') {
        this.superseded = true;
      } else {
        throw error as Error;
      }
    }
    await this.finishLocal(intent, generation);
  }
  private acceptCompleted(receipt: DebugResetCompleted, intent: ResetIntent): void {
    if (
      receipt.requestId !== intent.requestId ||
      receipt.previousChatId !== intent.expectedChatId ||
      receipt.chatId === intent.expectedChatId ||
      receipt.status !== 'completed'
    ) {
      throw scopeError();
    }
    this.completed = receipt;
  }
  private async finishLocal(intent: ResetIntent, generation: number): Promise<void> {
    this.state.phase = 'local_cleanup';
    if (this.superseded) {
      await this.chat.applySupersededReset(intent.expectedChatId);
    } else {
      await this.chat.applyReset(intent.expectedChatId);
    }
    if (generation !== this.generation) {
      return;
    }
    this.clearPresentation();
    this.journal.clear();
    this.chat.finishReset();
    this.intent = null;
    this.completed = null;
    this.superseded = false;
    this.state.hasIntent = false;
    this.state.phase = 'completed';
    this.state.serverPhase = null;
    this.state.notice = '已完成本地清理并取得当前聊天。';
    this.onReady();
  }
  private unknown(error: Error, generation: number): void {
    if (generation !== this.generation) {
      return;
    }
    this.state.phase = this.completed !== null ? 'local_cleanup' : 'unconfirmed';
    this.state.notice = readError(error);
  }
  private finishAttempt(generation: number): void {
    if (generation === this.generation) {
      this.state.busy = false;
      this.schedule();
    }
  }
  setVisible(value: boolean): void {
    this.visible = value;
    this.stopTimer();
    this.schedule();
  }
  setForeground(value: boolean): void {
    this.foreground = value;
    this.stopTimer();
    if (value && this.state.hasIntent) {
      this.reconcile();
    } else {
      this.schedule();
    }
  }
  private schedule(): void {
    if (
      !this.disposed &&
      this.visible &&
      this.foreground &&
      this.state.hasIntent &&
      !this.state.busy
    ) {
      this.timer = setTimeout(() => {
        this.timer = -1;
        this.reconcile();
      }, 1000);
    }
  }
  private stopTimer(): void {
    if (this.timer !== -1) {
      clearTimeout(this.timer);
      this.timer = -1;
    }
  }
  dispose(): void {
    this.disposed = true;
    this.generation++;
    this.stopTimer();
  }
}
