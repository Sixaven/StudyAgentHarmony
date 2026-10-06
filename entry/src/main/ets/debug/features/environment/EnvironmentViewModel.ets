import { DebugService } from '../../contracts/DebugService';
import { DebugEnvironment } from '../../contracts/DebugData';
import { ChatConfiguration } from '../../../chat/bootstrap/ChatConfig';
import { readError } from '../../state/DebugRead';
@ObservedV2
export class EnvironmentState {
  @Trace data: DebugEnvironment | null = null;
  @Trace loading: boolean = false;
  @Trace stale: boolean = false;
  @Trace notice: string = '';
  @Trace compatible: boolean = false;
  @Trace latencyMs: number | null = null;
  @Trace attemptedAt: string | null = null;
}
export class EnvironmentViewModel {
  state: EnvironmentState = new EnvironmentState();
  configuration: ChatConfiguration;
  private service: DebugService;
  private generation: number = 0;
  private changed: (data: DebugEnvironment | null) => void;
  constructor(
    service: DebugService,
    configuration: ChatConfiguration,
    changed: (data: DebugEnvironment | null) => void = () => {},
  ) {
    this.service = service;
    this.configuration = configuration;
    this.changed = changed;
  }
  async refresh(): Promise<void> {
    const generation = ++this.generation;
    const started = Date.now();
    this.state.loading = true;
    this.state.compatible = false;
    this.changed(null);
    this.state.notice = '';
    this.state.attemptedAt = new Date(started).toISOString();
    try {
      const data = await this.service.environment();
      if (generation !== this.generation) {
        return;
      }
      this.state.data = data;
      this.state.latencyMs = Date.now() - started;
      this.state.stale = false;
      this.state.compatible = data.protocolVersion === '0.4' && data.debugProtocolVersion === '1.0';
      this.changed(this.state.compatible ? data : null);
    } catch (error) {
      if (generation === this.generation) {
        this.state.stale = this.state.data !== null;
        this.state.notice = readError(error);
        this.state.compatible = false;
        this.state.latencyMs = Date.now() - started;
        this.changed(null);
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
    this.state.compatible = false;
    this.state.latencyMs = null;
    this.changed(null);
  }
}
