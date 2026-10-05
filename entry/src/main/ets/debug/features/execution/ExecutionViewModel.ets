import { DebugService, DebugServiceError } from '../../contracts/DebugService';
import { DebugTaskRead, DebugEventRecord } from '../../contracts/DebugExecution';
import { readError, scopeError } from '../../state/DebugRead';
@ObservedV2
export class ExecutionState {
  @Trace read: DebugTaskRead | null = null;
  @Trace events: DebugEventRecord[] = [];
  @Trace nextAfter: number = 0;
  @Trace hasMore: boolean = false;
  @Trace loading: boolean = false;
  @Trace stale: boolean = false;
  @Trace notice: string = '';
  @Trace eventsCheckedAt: string | null = null;
  @Trace eventsTruncated: boolean = false;
  @Trace droppedEventCount: number = 0;
}
export class ExecutionViewModel {
  state: ExecutionState = new ExecutionState();
  private service: DebugService;
  private identity: () => string | null;
  private generation: number = 0;
  private selectedTaskId: string | null = null;
  private pageBusy: boolean = false;
  constructor(service: DebugService, identity: () => string | null = () => null) {
    this.service = service;
    this.identity = identity;
  }
  async open(taskId?: string): Promise<void> {
    this.selectedTaskId = taskId ?? null;
    this.state.read = null;
    this.state.events = [];
    await this.refresh();
  }
  async refresh(): Promise<void> {
    const generation = ++this.generation;
    const chatId = this.identity();
    this.state.loading = true;
    this.state.notice = '';
    this.pageBusy = false;
    try {
      let data: DebugTaskRead;
      if (this.selectedTaskId === null) {
        data = await this.service.latestTask();
      } else {
        data = await this.service.task(this.selectedTaskId);
      }
      if (generation !== this.generation) {
        return;
      }
      if ((chatId !== null && data.chatId !== chatId) || this.identity() !== chatId) {
        throw scopeError();
      }
      this.state.read = data;
      this.state.stale = false;
      this.selectedTaskId = data.task?.taskId ?? null;
      this.state.events = [];
      this.state.nextAfter = 0;
      this.state.hasMore = false;
      if (data.task !== null) {
        await this.page(generation, 0);
      }
    } catch (error) {
      if (generation === this.generation) {
        if (
          error instanceof DebugServiceError &&
          error.code === 'not_found' &&
          this.selectedTaskId !== null
        ) {
          this.clear();
          await this.open();
          if (this.state.notice === '') {
            this.state.notice = '原任务已不可用，已读取当前最近任务。';
          }
          return;
        }
        this.state.notice = readError(error);
        this.state.stale = this.state.read !== null;
      }
    } finally {
      if (generation === this.generation) {
        this.state.loading = false;
      }
    }
  }
  private async page(generation: number, after: number, restarted: boolean = false): Promise<void> {
    const read = this.state.read;
    const taskId = this.selectedTaskId;
    if (read === null || taskId === null) {
      return;
    }
    const data = await this.service.events(taskId, after);
    if (generation !== this.generation) {
      return;
    }
    if (data.chatId !== read.chatId || data.taskId !== taskId) {
      throw scopeError();
    }
    if (data.serverInstanceId !== read.serverInstanceId) {
      this.state.events = [];
      this.state.nextAfter = 0;
      this.state.hasMore = false;
      if (restarted) {
        this.state.notice = '服务进程连续变化，请稍后刷新。';
        return;
      }
      const fresh = await this.service.task(taskId);
      if (generation !== this.generation) {
        return;
      }
      if (fresh.chatId !== read.chatId || fresh.task?.taskId !== taskId) {
        throw scopeError();
      }
      this.state.read = fresh;
      await this.page(generation, 0, true);
      return;
    }
    const ids = new Set<number>(this.state.events.map((event: DebugEventRecord) => event.eventId));
    const added = data.events.filter((event: DebugEventRecord) => !ids.has(event.eventId));
    this.state.events = this.state.events
      .concat(added)
      .sort((a: DebugEventRecord, b: DebugEventRecord) => a.eventId - b.eventId);
    this.state.nextAfter = data.nextAfter;
    this.state.hasMore = data.hasMore;
    this.state.eventsCheckedAt = data.checkedAt;
    this.state.eventsTruncated = data.truncated;
    this.state.droppedEventCount = data.droppedEventCount;
  }
  async loadMore(): Promise<void> {
    if (this.pageBusy || this.state.loading || !this.state.hasMore) {
      return;
    }
    const generation = this.generation;
    this.pageBusy = true;
    this.state.loading = true;
    try {
      await this.page(generation, this.state.nextAfter);
    } catch (error) {
      if (generation === this.generation) {
        this.state.notice = readError(error);
      }
    } finally {
      if (generation === this.generation) {
        this.pageBusy = false;
        this.state.loading = false;
      }
    }
  }
  invalidate(): void {
    this.generation++;
    this.pageBusy = false;
    this.state.loading = false;
  }
  clear(): void {
    this.invalidate();
    this.state.read = null;
    this.state.events = [];
    this.state.nextAfter = 0;
    this.state.hasMore = false;
    this.state.stale = false;
    this.state.notice = '';
    this.state.eventsCheckedAt = null;
    this.state.eventsTruncated = false;
    this.state.droppedEventCount = 0;
    this.selectedTaskId = null;
  }
}
