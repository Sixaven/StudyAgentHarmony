import { inputError } from './InputText';
import { ChatMessage, PendingMessage } from '../contracts/ChatMessage';
import { isActiveTask, TaskSnapshot, ReplyPreview } from '../contracts/ChatTask';

export type RequestPhase =
  | 'loading'
  | 'ready'
  | 'sending'
  | 'processing'
  | 'stopping'
  | 'checking'
  | 'failed';

@ObservedV2
export class ChatState {
  @Trace chatId: string | null = null;
  @Trace resetBarrier: boolean = false;
  @Trace messages: ChatMessage[] = [];
  @Trace pending: PendingMessage[] = [];
  @Trace replyPreviews: ReplyPreview[] = [];
  // Only explicit commits from the current task can transfer presentation state.
  @Trace messagePreviewIds: Map<string, string> = new Map();
  @Trace draft: string = '';
  @Trace phase: RequestPhase = 'loading';
  @Trace task: TaskSnapshot | null = null;
  @Trace olderCursor: string | null = null;
  @Trace initialLoadFailed: boolean = false;
  @Trace initialized: boolean = false;
  @Trace loadingOlder: boolean = false;
  @Trace notice: string = '';
  @Trace hasUnconfirmed: boolean = false;
  @Trace controlBusy: boolean = false;

  get previewsFrozen(): boolean {
    return this.phase !== 'processing';
  }

  get canSend(): boolean {
    const idle = this.phase === 'ready' || this.phase === 'failed';
    return (
      !this.resetBarrier &&
      this.chatId !== null &&
      this.initialized &&
      !this.initialLoadFailed &&
      !this.hasUnconfirmed &&
      !this.controlBusy &&
      idle &&
      !isActiveTask(this.task) &&
      this.pending.length === 0 &&
      inputError(this.draft) === ''
    );
  }

  get canStop(): boolean {
    return (
      !this.resetBarrier &&
      this.chatId !== null &&
      !this.controlBusy &&
      !this.hasUnconfirmed &&
      this.phase === 'processing' &&
      isActiveTask(this.task)
    );
  }

  get canRetryTask(): boolean {
    return (
      !this.resetBarrier &&
      this.chatId !== null &&
      !this.controlBusy &&
      !this.hasUnconfirmed &&
      !this.initialLoadFailed &&
      (this.phase === 'ready' || this.phase === 'failed') &&
      this.task !== null &&
      this.task.canRetry &&
      !isActiveTask(this.task)
    );
  }

  get canRetry(): boolean {
    return (
      !this.resetBarrier &&
      !this.controlBusy &&
      (this.canRetryLoad || this.hasUnconfirmed || this.phase === 'checking' || this.canRetryTask)
    );
  }

  get canRetryLoad(): boolean {
    return !this.resetBarrier && this.initialLoadFailed && this.phase === 'failed';
  }
}
