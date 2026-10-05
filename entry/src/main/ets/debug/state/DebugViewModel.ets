import { DebugFeatureId } from '../contracts/DebugFeature';
import { DebugState } from './DebugState';
export class DebugViewModel {
  state: DebugState = new DebugState();
  generation: number = 0;
  private invalidators: (() => void)[] = [];
  private closeSources: () => void;
  constructor(closeSources: () => void = () => {}) {
    this.closeSources = closeSources;
  }
  setSourceCloser(closeSources: () => void): void {
    this.closeSources = closeSources;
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
    this.state.detail = null;
    this.state.sheetVisible = true;
  }
  openDetail(id: DebugFeatureId): void {
    if (id === 'reset-learning') {
      this.state.notice = '重置功能尚未接入，不能执行。';
      return;
    }
    this.invalidate();
    this.state.sheetVisible = false;
    this.state.detail = id;
  }
  back(): void {
    this.openList();
  }
  close(): void {
    this.invalidate();
    this.state.sheetVisible = false;
    this.state.detail = null;
  }
}
