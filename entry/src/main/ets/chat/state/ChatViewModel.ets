import {
  MemoryPendingRequestStore,
  PendingOperation,
  PendingRequestStore,
} from '../recovery/PendingRequestStore';
import { ChatMessage } from '../contracts/ChatMessage';
import { util } from '@kit.ArkTS';
import {
  ChatService,
  ChatServiceError,
  ChatSubscription,
  ChatSnapshot,
  SendRequest,
} from '../contracts/ChatService';
import { inputError } from './InputText';
import { ChatEvent, isActiveTask, TaskSnapshot, ReplyPreview } from '../contracts/ChatTask';
import { ChatState } from './ChatState';
import { mergeMessages, remainingPending } from './MessageCollection';

export class ChatViewModel {
  readonly state: ChatState = new ChatState();
  private service: ChatService;
  private observedRevision: number = -1;
  private streamRevision: number = 0;
  private previewTaskId: string = '';
  private stoppingTaskId: string | null = null;
  private endedDrafts: Set<string> = new Set();
  private loadGeneration: number = 0;
  private operationGeneration: number = 0;
  private draftRevision: number = 0;
  private subscription: ChatSubscription | null = null;
  private observationGeneration: number = 0;

  private store: PendingRequestStore;
  private nextRequestId: () => string;
  private identityListeners: ((previous: string | null, current: string | null) => void)[] = [];

  constructor(
    service: ChatService,
    store: PendingRequestStore = new MemoryPendingRequestStore(),
    nextRequestId: () => string = () => util.generateRandomUUID(true),
  ) {
    this.service = service;
    this.store = store;
    this.nextRequestId = nextRequestId;
  }

  async load(): Promise<void> {
    if (this.state.controlBusy || this.state.resetBarrier) {
      return;
    }
    const generation = ++this.loadGeneration;
    this.releaseObservation();
    this.state.phase = 'loading';
    this.state.initialLoadFailed = false;
    this.state.notice = '';
    try {
      const pending = this.store.read();
      this.state.hasUnconfirmed = pending !== null;
      let snapshot = await this.service.loadChat();
      if (generation !== this.loadGeneration) {
        return;
      }
      let identityNotice = '';
      if (
        pending !== null &&
        pending.expectedChatId !== null &&
        pending.expectedChatId !== snapshot.chatId
      ) {
        this.clearPending();
        this.clearLocalState();
        identityNotice = '聊天已重置，旧请求不会在新聊天重放。';
      } else if (pending !== null) {
        this.stoppingTaskId = pending.kind === 'stop' ? pending.taskId : null;
        if (pending.kind === 'send') {
          this.state.pending = [{ requestId: pending.requestId, text: pending.text }];
        }
        try {
          const result = await this.service.findRequest(pending.requestId);
          if (generation !== this.loadGeneration) {
            return;
          }
          if (
            result.kind !== pending.kind ||
            result.task.chatId !== snapshot.chatId ||
            (pending.kind === 'stop' && result.task.taskId !== pending.taskId)
          ) {
            throw new Error('请求核对结果不一致。');
          }
          snapshot = await this.service.loadChat();
          if (generation !== this.loadGeneration) {
            return;
          }
          this.clearPending();
          if (result.task.chatId === snapshot.chatId) {
            snapshot.messages = mergeMessages(snapshot.messages, result.task.savedMessages);
          }
        } catch (error) {
          if (
            !(
              error instanceof ChatServiceError &&
              error.kind === 'rejected' &&
              error.detail.code === 'not_found'
            )
          ) {
            throw error as Error;
          }
          if (pending.expectedChatId === null) {
            identityNotice = '旧版未确认请求缺少聊天身份，只能核对，不能重放。';
          }
        }
      }
      if (generation !== this.loadGeneration) {
        return;
      }
      if (this.state.chatId !== null && this.state.chatId !== snapshot.chatId) {
        this.clearLocalState();
        identityNotice = '聊天已重置，已读取当前聊天。';
      }
      this.applyLoadedSnapshot(snapshot);
      if (this.state.hasUnconfirmed) {
        this.state.phase = 'checking';
        this.state.notice = identityNotice || '上次请求尚未接受，点击重试继续核对并重发。';
      } else if (isActiveTask(this.state.task) && this.state.task !== null) {
        this.observe(this.state.task);
      }
      if (identityNotice !== '') {
        this.state.notice = identityNotice;
      }
    } catch {
      if (generation !== this.loadGeneration) {
        return;
      }
      this.state.phase = 'failed';
      this.state.initialLoadFailed = true;
      this.state.notice = '暂时无法确认服务端状态，请重试。';
    }
  }

  onChatIdentityChange(
    callback: (previous: string | null, current: string | null) => void,
  ): () => void {
    this.identityListeners.push(callback);
    return () => {
      this.identityListeners = this.identityListeners.filter((item) => item !== callback);
    };
  }

  private notifyIdentity(previous: string | null): void {
    if (previous !== this.state.chatId) {
      for (const listener of this.identityListeners) {
        listener(previous, this.state.chatId);
      }
    }
  }

  private applyLoadedSnapshot(snapshot: ChatSnapshot): void {
    const previous = this.state.chatId;
    this.state.chatId = snapshot.chatId;
    this.notifyIdentity(previous);
    this.merge(snapshot.messages);
    this.state.olderCursor = snapshot.olderCursor;
    if (snapshot.latestTask !== null) {
      this.merge(snapshot.latestTask.savedMessages);
    }
    this.applyTaskSnapshot(snapshot.activeTask ?? snapshot.latestTask);
    this.state.initialized = true;
  }

  private clearLocalState(): void {
    const previous = this.state.chatId;
    this.state.chatId = null;
    this.state.messages = [];
    this.state.pending = [];
    this.state.draft = '';
    this.draftRevision++;
    this.state.task = null;
    this.state.olderCursor = null;
    this.state.notice = '';
    this.state.initialized = false;
    this.state.initialLoadFailed = false;
    this.state.loadingOlder = false;
    this.state.controlBusy = false;
    this.state.hasUnconfirmed = false;
    this.observedRevision = -1;
    this.stoppingTaskId = null;
    this.resetPreviews('');
    this.notifyIdentity(previous);
  }

  beginReset(): void {
    this.state.resetBarrier = true;
    this.loadGeneration++;
    this.operationGeneration++;
    this.releaseObservation();
    this.state.controlBusy = false;
    this.state.loadingOlder = false;
  }

  async applyReset(previousChatId: string): Promise<void> {
    this.store.clear();
    this.clearLocalState();
    const generation = this.loadGeneration;
    const snapshot = await this.service.loadChat();
    if (
      generation !== this.loadGeneration ||
      !this.state.resetBarrier ||
      snapshot.chatId === previousChatId
    ) {
      throw new Error('尚未确认服务端已换代，请继续完成本地清理。');
    }
    this.applyLoadedSnapshot(snapshot);
  }

  async applySupersededReset(previousChatId: string): Promise<void> {
    const generation = this.loadGeneration;
    const snapshot = await this.service.loadChat();
    if (
      generation !== this.loadGeneration ||
      !this.state.resetBarrier ||
      snapshot.chatId === previousChatId
    ) {
      throw new Error('无法确认旧重置已被替代。');
    }
    this.store.clear();
    this.clearLocalState();
    this.applyLoadedSnapshot(snapshot);
  }

  finishReset(): void {
    if (!this.state.initialized || this.state.chatId === null) {
      throw new Error('尚未取得新的聊天快照。');
    }
    this.state.resetBarrier = false;
    if (isActiveTask(this.state.task) && this.state.task !== null) {
      this.observe(this.state.task);
    }
  }

  private clearPending(): void {
    this.store.clear();
    this.state.hasUnconfirmed = false;
    this.stoppingTaskId = null;
  }

  dispose(): void {
    this.loadGeneration++;
    this.operationGeneration++;
    this.state.controlBusy = false;
    this.state.phase = 'checking';
    this.releaseObservation();
  }

  setDraft(text: string): void {
    this.draftRevision++;
    this.state.draft = text;
  }

  merge(messages: ChatMessage[]): void {
    const current = this.state.chatId;
    const scoped =
      current === null
        ? messages
        : messages.filter((message: ChatMessage) => message.chatId === current);
    this.state.messages = mergeMessages(this.state.messages, scoped);
    this.state.pending = remainingPending(this.state.pending, this.state.messages);
  }

  private resetPreviews(taskId: string): void {
    this.previewTaskId = taskId;
    this.streamRevision = 0;
    this.endedDrafts.clear();
    this.state.replyPreviews = [];
    this.state.messagePreviewIds = new Map();
  }

  private closePreview(draftId: string): void {
    this.endedDrafts.add(draftId);
    this.state.replyPreviews = this.state.replyPreviews.filter((preview: ReplyPreview) => {
      return preview.draftId !== draftId;
    });
  }

  private copyPreview(preview: ReplyPreview): ReplyPreview {
    return {
      draftId: preview.draftId,
      order: preview.order,
      text: preview.text,
      revision: preview.revision,
    };
  }

  applyTask(task: TaskSnapshot | null): void {
    if (
      this.state.resetBarrier ||
      (task !== null && this.state.chatId !== null && task.chatId !== this.state.chatId)
    ) {
      return;
    }
    this.applyTaskSnapshot(task);
  }

  private applyTaskSnapshot(task: TaskSnapshot | null): void {
    if (task === null) {
      this.releaseObservation();
      this.state.task = null;
      this.observedRevision = -1;
      this.resetPreviews('');
      this.stoppingTaskId = null;
      this.state.phase = 'ready';
      return;
    }
    // Saved facts are useful even when the accompanying status snapshot is old.
    this.merge(task.savedMessages);
    const current = this.state.task;
    const sameTask = current !== null && current.taskId === task.taskId;
    if (
      sameTask &&
      (current!.revision > task.revision ||
        this.observedRevision > task.revision ||
        (!isActiveTask(current) && isActiveTask(task)))
    ) {
      return;
    }
    if (this.previewTaskId !== task.taskId) {
      this.releaseObservation();
      this.resetPreviews(task.taskId);
      this.observedRevision = -1;
    }
    const holdStop = this.stoppingTaskId === task.taskId && isActiveTask(task);
    const previousPhase = this.state.phase;
    this.observedRevision = Math.max(this.observedRevision, task.revision);
    this.state.task = task;
    this.state.notice = '';
    if (!isActiveTask(task)) {
      // Durable terminal state wins even after a restart resets the memory counter.
      this.state.replyPreviews = [];
      this.stoppingTaskId = null;
    } else if (
      !holdStop &&
      (task.status !== 'stopping' || this.state.replyPreviews.length === 0) &&
      task.streamRevision >= this.streamRevision
    ) {
      this.streamRevision = task.streamRevision;
      this.state.replyPreviews = task.previews
        .filter((preview: ReplyPreview) => {
          return !this.endedDrafts.has(preview.draftId);
        })
        .map((preview: ReplyPreview) => this.copyPreview(preview))
        .sort((left: ReplyPreview, right: ReplyPreview) => left.order - right.order);
    }
    if (holdStop) {
      // A running snapshot cannot undo an unconfirmed local stop operation.
      this.state.phase =
        previousPhase === 'checking' || previousPhase === 'loading' ? 'checking' : 'stopping';
    } else if (task.status === 'running') {
      this.state.phase = 'processing';
    } else if (task.status === 'stopping') {
      this.state.phase = 'stopping';
    } else if (task.status === 'failed') {
      this.state.phase = 'failed';
      this.state.notice =
        task.reason === 'server_restarted'
          ? '服务已重启，上次处理已结束，已保存的内容仍可阅读。'
          : (task.error?.message ?? '');
    } else {
      this.state.phase = 'ready';
      this.state.notice = task.status === 'cancelled' ? '已停止，已保存的内容仍可阅读。' : '';
    }
  }

  private applyReplyEvent(event: ChatEvent): void {
    const task = this.state.task;
    const revision = event.streamRevision ?? 0;
    if (
      task === null ||
      !isActiveTask(task) ||
      task.taskId !== event.taskId ||
      this.state.phase !== 'processing' ||
      (event.taskRevision ?? 0) < this.observedRevision ||
      revision <= this.streamRevision
    ) {
      return;
    }
    this.observedRevision = Math.max(this.observedRevision, event.taskRevision ?? 0);
    if (event.event === 'reply_discarded' && event.draftId !== undefined) {
      this.streamRevision = revision;
      this.closePreview(event.draftId);
    } else if (event.event === 'reply_preview' && event.preview !== undefined) {
      this.streamRevision = revision;
      if (this.endedDrafts.has(event.preview.draftId)) {
        return;
      }
      const preview = this.copyPreview(event.preview);
      const remaining = this.state.replyPreviews.filter(
        (item: ReplyPreview) => item.draftId !== preview.draftId,
      );
      this.state.replyPreviews = remaining
        .concat([preview])
        .sort((left: ReplyPreview, right: ReplyPreview) => left.order - right.order);
    }
  }

  async loadOlder(): Promise<void> {
    const generation = this.loadGeneration;
    const cursor = this.state.olderCursor;
    if (this.state.resetBarrier || cursor === null || this.state.loadingOlder) {
      return;
    }
    this.state.loadingOlder = true;
    try {
      const page = await this.service.loadOlder(cursor);
      if (generation !== this.loadGeneration) {
        return;
      }
      this.merge(page.messages);
      this.state.olderCursor = page.olderCursor;
    } catch {
      if (generation !== this.loadGeneration) {
        return;
      }
      this.state.notice = '更早的消息暂时无法加载，请重试。';
    } finally {
      if (generation === this.loadGeneration) {
        this.state.loadingOlder = false;
      }
    }
  }

  async requestSend(): Promise<void> {
    const validation = inputError(this.state.draft);
    if (validation !== '') {
      this.state.notice = validation;
      return;
    }
    if (!this.state.canSend) {
      return;
    }
    const chatId = this.state.chatId;
    if (chatId === null || this.state.resetBarrier) {
      return;
    }
    const request: SendRequest = {
      requestId: this.nextRequestId(),
      expectedChatId: chatId,
      text: this.state.draft,
    };
    try {
      this.store.save({
        kind: 'send',
        requestId: request.requestId,
        expectedChatId: chatId,
        text: request.text,
        taskId: '',
      });
      this.state.hasUnconfirmed = true;
    } catch {
      this.state.hasUnconfirmed = true;
      this.state.phase = 'checking';
      this.state.notice = '无法保存待确认请求，尚未发送，请稍后重试。';
      return;
    }
    this.state.controlBusy = true;
    const generation = ++this.operationGeneration;
    const sentDraftRevision = this.draftRevision;
    this.releaseObservation();
    this.state.pending = [{ requestId: request.requestId, text: request.text }];
    this.state.draft = '';
    this.state.phase = 'sending';
    this.state.notice = '';
    try {
      const accepted = await this.service.send(request);
      if (generation !== this.operationGeneration) {
        return;
      }
      this.clearPending();
      this.merge([accepted.userMessage]);
      this.applyTask(accepted.task);
      if (isActiveTask(this.state.task)) {
        this.observe(accepted.task);
      }
    } catch (error) {
      if (generation !== this.operationGeneration) {
        return;
      }
      if (error instanceof ChatServiceError && error.kind === 'rejected') {
        try {
          this.clearPending();
        } catch {
          this.state.phase = 'checking';
          this.state.notice = '请求未接受，但本地记录尚未清理，请重试。';
          return;
        }
        this.state.pending = [];
        this.state.phase = 'ready';
        this.state.notice = error.detail.message;
        // A later edit, including deliberately clearing a draft, always wins.
        if (sentDraftRevision === this.draftRevision) {
          this.state.draft = request.text;
        }
        if (
          error.detail.code === 'busy' ||
          error.detail.code === 'request_conflict' ||
          error.detail.code === 'stale_chat'
        ) {
          this.state.controlBusy = false;
          await this.load();
          if (generation === this.operationGeneration) {
            this.state.notice = error.detail.message;
          }
        }
      } else {
        this.state.phase = 'checking';
        this.state.notice = '连接已断开，发送结果尚未确认。';
      }
    } finally {
      if (generation === this.operationGeneration) {
        this.state.controlBusy = false;
      }
    }
  }

  private releaseObservation(): void {
    this.observationGeneration++;
    this.subscription?.dispose();
    this.subscription = null;
  }

  private observe(task: TaskSnapshot): void {
    this.releaseObservation();
    const generation = this.observationGeneration;
    const subscription = this.service.subscribe(task.taskId, {
      onEvent: (event: ChatEvent) => {
        const current = this.state.task;
        if (
          generation !== this.observationGeneration ||
          event.taskId !== task.taskId ||
          event.chatId !== task.chatId ||
          event.requestId !== task.requestId ||
          current === null ||
          current.taskId !== task.taskId ||
          current.chatId !== task.chatId ||
          current.requestId !== task.requestId
        ) {
          return;
        }
        if (event.event === 'message_saved' && event.message !== undefined) {
          this.merge([event.message]);
          this.streamRevision = Math.max(this.streamRevision, event.streamRevision ?? 0);
          if (event.committedDraftId !== undefined && event.committedDraftId !== null) {
            // A replay must not transfer the same draft again or rewrite a message association.
            if (
              !this.endedDrafts.has(event.committedDraftId) &&
              !this.state.messagePreviewIds.has(event.message.messageId)
            ) {
              const identities = new Map(this.state.messagePreviewIds);
              identities.set(event.message.messageId, event.committedDraftId);
              this.state.messagePreviewIds = identities;
            }
            this.closePreview(event.committedDraftId);
          }
          if (event.taskRevision !== undefined) {
            this.observedRevision = Math.max(this.observedRevision, event.taskRevision);
          }
        } else if (event.event === 'reply_preview' || event.event === 'reply_discarded') {
          this.applyReplyEvent(event);
        } else if (event.event === 'task_snapshot' || event.event === 'task_finished') {
          if (
            event.task !== undefined &&
            event.task.taskId === task.taskId &&
            event.task.chatId === task.chatId &&
            event.task.requestId === task.requestId
          ) {
            this.applyTask(event.task);
            if (!isActiveTask(this.state.task)) {
              this.releaseObservation();
            }
          }
        } else if (event.event === 'task_progress' && this.state.phase === 'processing') {
          if (event.phase === 'searching') {
            this.state.notice = '正在查找相关资料…';
          } else if (event.phase === 'saving') {
            this.state.notice = '正在保存回复…';
          } else {
            this.state.notice = '';
          }
        }
      },
      onError: () => {
        if (generation === this.observationGeneration && isActiveTask(this.state.task)) {
          this.state.phase = 'checking';
          this.state.notice = '连接已断开，已保存的内容仍可阅读。';
          this.releaseObservation();
        }
      },
    });
    // Some adapters deliver the initial (possibly terminal) snapshot synchronously.
    if (generation === this.observationGeneration) {
      this.subscription = subscription;
    } else {
      subscription.dispose();
    }
  }

  async requestStop(): Promise<void> {
    const task = this.state.task;
    if (!this.state.canStop || task === null) {
      return;
    }
    await this.startControl('stop', task.taskId);
  }

  async requestRetry(): Promise<void> {
    if (this.state.resetBarrier || this.state.controlBusy) {
      return;
    }
    if (this.state.canRetryLoad) {
      await this.load();
      return;
    }
    if (this.state.hasUnconfirmed || this.state.phase === 'checking') {
      await this.reconcile();
    } else if (this.state.canRetryTask && this.state.task !== null) {
      await this.startControl('retry', this.state.task.taskId);
    }
  }

  private async startControl(kind: 'stop' | 'retry', taskId: string): Promise<void> {
    const chatId = this.state.chatId;
    if (chatId === null || this.state.resetBarrier) {
      return;
    }
    const operation: PendingOperation = {
      expectedChatId: chatId,
      kind: kind,
      requestId: this.nextRequestId(),
      taskId: taskId,
      text: '',
    };
    try {
      this.store.save(operation);
      this.state.hasUnconfirmed = true;
    } catch {
      this.state.hasUnconfirmed = true;
      this.state.phase = 'checking';
      this.state.notice = '无法保存待确认请求，操作尚未发出，请稍后重试。';
      return;
    }
    const generation = ++this.operationGeneration;
    this.state.controlBusy = true;
    this.stoppingTaskId = kind === 'stop' ? taskId : null;
    this.state.phase = kind === 'stop' ? 'stopping' : 'sending';
    try {
      await this.replay(operation, generation);
    } catch (error) {
      await this.handleControlError(error, generation);
    } finally {
      if (generation === this.operationGeneration) {
        this.state.controlBusy = false;
      }
    }
  }

  private async replay(operation: PendingOperation, generation: number): Promise<void> {
    const expectedChatId = operation.expectedChatId;
    if (expectedChatId === null) {
      throw new Error('缺少原聊天身份，不能重放。');
    }
    let task: TaskSnapshot;
    if (operation.kind === 'send') {
      const accepted = await this.service.send({
        requestId: operation.requestId,
        expectedChatId: expectedChatId,
        text: operation.text,
      });
      task = accepted.task;
      if (generation === this.operationGeneration) {
        this.merge([accepted.userMessage]);
      }
    } else if (operation.kind === 'stop') {
      task = await this.service.stop(operation.taskId, operation.requestId, expectedChatId);
    } else {
      task = await this.service.retry(operation.taskId, operation.requestId, expectedChatId);
    }
    if (generation !== this.operationGeneration) {
      return;
    }
    this.clearPending();
    this.applyTask(task);
    // A newer terminal event may have won the race with the HTTP response.
    if (isActiveTask(this.state.task) && this.state.task !== null) {
      this.observe(this.state.task);
    }
  }

  private async handleControlError(error: Error, generation: number): Promise<void> {
    if (generation !== this.operationGeneration) {
      return;
    }
    if (error instanceof ChatServiceError && error.kind === 'rejected') {
      try {
        this.clearPending();
        this.state.pending = [];
      } catch {
        this.state.phase = 'checking';
        this.state.notice = '本地记录尚未清理，请重试。';
        return;
      }
      this.state.controlBusy = false;
      await this.load();
      if (generation === this.operationGeneration) {
        this.state.notice = error.detail.message;
      }
    } else {
      this.state.phase = 'checking';
      this.state.notice = '连接已断开，点击重试确认上次操作结果。';
    }
  }

  private async reconcile(): Promise<void> {
    if (this.state.resetBarrier) {
      return;
    }
    const generation = ++this.operationGeneration;
    this.state.controlBusy = true;
    try {
      const operation = this.store.read();
      if (operation !== null) {
        const current = await this.service.loadChat();
        if (generation !== this.operationGeneration) {
          return;
        }
        if (operation.expectedChatId !== null && operation.expectedChatId !== current.chatId) {
          this.clearPending();
          this.clearLocalState();
          this.applyLoadedSnapshot(current);
          this.state.notice = '聊天已重置，旧请求不会在新聊天重放。';
          return;
        }
        let missing = false;
        try {
          const result = await this.service.findRequest(operation.requestId);
          if (generation !== this.operationGeneration) {
            return;
          }
          if (
            result.kind !== operation.kind ||
            result.task.chatId !== current.chatId ||
            (operation.kind === 'stop' && result.task.taskId !== operation.taskId)
          ) {
            throw new Error('请求核对结果不一致。');
          }
          this.merge(result.task.savedMessages);
          this.clearPending();
        } catch (error) {
          if (
            error instanceof ChatServiceError &&
            error.kind === 'rejected' &&
            error.detail.code === 'not_found'
          ) {
            missing = true;
          } else {
            throw error as Error;
          }
        }
        if (generation !== this.operationGeneration) {
          return;
        }
        if (missing) {
          if (operation.expectedChatId === null) {
            this.state.phase = 'checking';
            this.state.notice = '旧版未确认请求缺少聊天身份，只能核对，不能重放。';
            return;
          }
          try {
            await this.replay(operation, generation);
          } catch (error) {
            await this.handleControlError(error, generation);
            return;
          }
        }
      }
      if (generation === this.operationGeneration) {
        this.state.controlBusy = false;
        await this.load();
      }
    } catch {
      if (generation === this.operationGeneration) {
        this.state.phase = 'checking';
        this.state.notice = '暂时无法确认上次结果，请稍后重试。';
      }
    } finally {
      if (generation === this.operationGeneration) {
        this.state.controlBusy = false;
      }
    }
  }
}
