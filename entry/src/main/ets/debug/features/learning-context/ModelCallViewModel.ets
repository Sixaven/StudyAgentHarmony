import { DebugService } from '../../contracts/DebugService';
import { DebugModelCallRead, DebugModelCallIndex } from '../../contracts/DebugExecution';
import { readError, scopeError } from '../../state/DebugRead';
@ObservedV2
export class ModelCallState {
  @Trace read: DebugModelCallRead | null = null;
  @Trace indexTruncated: boolean = false;
  @Trace indexCheckedAt: string | null = null;
  @Trace calls: DebugModelCallIndex[] = [];
  @Trace taskId: string | null = null;
  @Trace callId: string | null = null;
  @Trace loading: boolean = false;
  @Trace stale: boolean = false;
  @Trace notice: string = '';
}
export class ModelCallViewModel {
  state: ModelCallState = new ModelCallState();
  private service: DebugService;
  private identity: () => string | null;
  private generation: number = 0;
  constructor(service: DebugService, identity: () => string | null = () => null) {
    this.service = service;
    this.identity = identity;
  }
  async latest(): Promise<void> {
    const generation = ++this.generation;
    const chatId = this.identity();
    this.state.loading = true;
    this.state.notice = '';
    try {
      const result = await this.service.latestTask();
      if (generation !== this.generation) {
        return;
      }
      if ((chatId !== null && result.chatId !== chatId) || this.identity() !== chatId) {
        throw scopeError();
      }
      this.state.calls = result.modelCalls;
      this.state.indexTruncated = result.modelCallsTruncated;
      this.state.indexCheckedAt = result.checkedAt;
      this.state.taskId = result.task?.taskId ?? null;
      this.state.read = null;
      this.state.callId = null;
      if (result.task === null || result.modelCalls.length === 0) {
        this.state.notice = '当前任务没有可读取的模型调用；不会重新调用模型。';
      } else {
        await this.select(result.task.taskId, result.modelCalls[0].callId);
      }
    } catch (error) {
      if (generation === this.generation) {
        this.state.notice = readError(error);
      }
    } finally {
      if (generation === this.generation) {
        this.state.loading = false;
      }
    }
  }
  async select(taskId: string, callId: string): Promise<void> {
    const generation = ++this.generation;
    const chatId = this.identity();
    if (this.state.taskId !== taskId) {
      this.state.calls = [];
      this.state.indexTruncated = false;
      this.state.indexCheckedAt = null;
    }
    const changed = this.state.taskId !== taskId || this.state.callId !== callId;
    if (changed) {
      this.state.read = null;
      this.state.stale = false;
    }
    this.state.taskId = taskId;
    this.state.callId = callId;
    this.state.loading = true;
    this.state.notice = '';
    try {
      const data = await this.service.modelCall(taskId, callId);
      if (generation !== this.generation) {
        return;
      }
      if (
        (chatId !== null && data.chatId !== chatId) ||
        this.identity() !== chatId ||
        data.taskId !== taskId ||
        data.call.callId !== callId
      ) {
        throw scopeError();
      }
      this.state.read = data;
      this.state.stale = false;
    } catch (error) {
      if (generation === this.generation) {
        this.state.notice = readError(error);
        this.state.stale = this.state.read !== null;
      }
    } finally {
      if (generation === this.generation) {
        this.state.loading = false;
      }
    }
  }
  async refresh(): Promise<void> {
    if (this.state.taskId !== null && this.state.callId !== null) {
      await this.select(this.state.taskId, this.state.callId);
    } else {
      await this.latest();
    }
  }
  invalidate(): void {
    this.generation++;
    this.state.loading = false;
  }
  clear(): void {
    this.invalidate();
    this.state.read = null;
    this.state.calls = [];
    this.state.indexTruncated = false;
    this.state.indexCheckedAt = null;
    this.state.taskId = null;
    this.state.callId = null;
    this.state.stale = false;
    this.state.notice = '';
  }
}
