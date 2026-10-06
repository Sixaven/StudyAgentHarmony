import { DebugFeatureId } from '../contracts/DebugFeature';
import { DebugState } from './DebugState';
export class DebugViewModel {
  state: DebugState = new DebugState();
  generation: number = 0;
  private invalidators: (() => void)[] = [];
  private resetCleaner: () => void = () => {};
  private closeSources: () => void;
  private checkEnvironment: () => void = () => {};
  setEnvironmentCheck(callback: () => void): void {
    this.checkEnvironment = callback;
  }
  canReset(chatId: string | null, barrier: boolean, hasIntent: boolean, busy: boolean): boolean {
    if (busy) {
      return false;
    }
    if (hasIntent) {
      return true;
    }
    return this.state.capabilities?.resetLearning === true && chatId !== null && !barrier;
  }
  constructor(closeSources: () => void = () => {}) {
    this.closeSources = closeSources;
  }
  setSourceCloser(closeSources: () => void): void {
    this.closeSources = closeSources;
  }
  setResetCleaner(callback: () => void): void {
    this.resetCleaner = callback;
  }
  clearForReset(): void {
    this.close();
    this.resetCleaner();
    this.state.notice = '';
    this.state.executionSummary = '尚未读取';
    this.state.learningSummary = '尚未读取';
  }
  onInvalidate(callback: () => void): void {
    this.invalidators.push(callback);
  }
  invalidate(): void {
    this.generation++;
    for (const callback of this.invalidators) {
      callback();
    }
  }
  openList(): void {
    this.closeSources();
    this.invalidate();
    this.state.returning = false;
    this.state.returnDetail = null;
    this.state.detail = null;
    this.state.sheetVisible = true;
    this.checkEnvironment();
  }
  openDetail(id: DebugFeatureId): void {
    if (id === 'reset-learning') {
      this.state.notice = '重置功能尚未接入，不能执行。';
      return;
    }
    this.invalidate();
    this.state.sheetVisible = false;
    this.state.returning = false;
    this.state.returnDetail = null;
    this.state.detail = id;
  }
  openRelatedDetail(id: DebugFeatureId, from: DebugFeatureId): void {
    this.openDetail(id);
    this.state.returnDetail = from;
  }
  back(): void {
    if (this.state.returnDetail !== null) {
      const previous = this.state.returnDetail;
      this.invalidate();
      this.state.returning = false;
      this.state.returnDetail = null;
      this.state.returning = true;
      this.state.detail = previous;
      this.state.sheetVisible = false;
      return;
    }
    this.openList();
  }
  close(): void {
    this.invalidate();
    this.state.sheetVisible = false;
    this.state.returning = false;
    this.state.returnDetail = null;
    this.state.detail = null;
  }
}
