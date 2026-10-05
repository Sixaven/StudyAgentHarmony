import { DebugService } from '../../contracts/DebugService';
import { DebugLearningContext } from '../../contracts/DebugData';
import { readError, scopeError } from '../../state/DebugRead';
@ObservedV2
export class LearningContextState {
  @Trace data: DebugLearningContext | null = null;
  @Trace loading: boolean = false;
  @Trace stale: boolean = false;
  @Trace notice: string = '';
}
export class LearningContextViewModel {
  state: LearningContextState = new LearningContextState();
  private service: DebugService;
  private identity: () => string | null;
  private generation: number = 0;
  constructor(service: DebugService, identity: () => string | null = () => null) {
    this.service = service;
    this.identity = identity;
  }
  async refresh(): Promise<void> {
    const generation = ++this.generation;
    const chatId = this.identity();
    this.state.loading = true;
    this.state.notice = '';
    try {
      const data = await this.service.learningContext();
      if (generation !== this.generation) {
        return;
      }
      if ((chatId !== null && data.chatId !== chatId) || this.identity() !== chatId) {
        throw scopeError();
      }
      this.state.data = data;
      this.state.stale = false;
    } catch (error) {
      if (generation === this.generation) {
        this.state.notice = readError(error);
        this.state.stale = this.state.data !== null;
      }
    } finally {
      if (generation === this.generation) {
        this.state.loading = false;
      }
    }
  }
  invalidate(): void {
    this.generation++;
    this.state.loading = false;
  }
  clear(): void {
    this.invalidate();
    this.state.data = null;
    this.state.stale = false;
    this.state.notice = '';
  }
}
