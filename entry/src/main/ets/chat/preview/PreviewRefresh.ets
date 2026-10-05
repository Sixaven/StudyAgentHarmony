import { ReplyPreview } from '../contracts/ChatTask';

export interface PreviewDisplay {
  taskId: string;
  previews: ReplyPreview[];
  frozen: boolean;
}

export interface PreviewTimer {
  now(): number;
  schedule(callback: () => void, delay: number): number;
  cancel(id: number): void;
}

export class SystemPreviewTimer implements PreviewTimer {
  now(): number {
    return Date.now();
  }

  schedule(callback: () => void, delay: number): number {
    return setTimeout(callback, delay);
  }

  cancel(id: number): void {
    clearTimeout(id);
  }
}

// Facts are already merged by the ViewModel. This buffer only controls display cadence.
export class PreviewRefresh {
  private timerId: number = -1;
  private generation: number = 0;
  private disposed: boolean = false;
  private lastDisplayAt: number = 0;
  private criticalKey: string | null = null;
  private displayedKey: string = '';
  private latest: PreviewDisplay | null = null;
  private onDisplay: (display: PreviewDisplay) => void;
  private timer: PreviewTimer;

  constructor(onDisplay: (display: PreviewDisplay) => void,
    timer: PreviewTimer = new SystemPreviewTimer()) {
    this.onDisplay = onDisplay;
    this.timer = timer;
  }

  update(taskId: string, previews: ReplyPreview[], frozen: boolean,
    formalIds: string[], commits: Map<string, string>): void {
    if (this.disposed) {
      return;
    }
    const sorted = previews.slice().sort((left: ReplyPreview, right: ReplyPreview) => {
      return left.order - right.order;
    });
    this.latest = {
      taskId: taskId, frozen: frozen,
      previews: sorted.map((preview: ReplyPreview): ReplyPreview => {
        return { draftId: preview.draftId, order: preview.order,
          text: preview.text, revision: preview.revision };
      })
    };
    const identities = sorted.map((preview: ReplyPreview) => {
      return JSON.stringify([preview.draftId, preview.order.toString()]);
    });
    const associations: string[] = [];
    commits.forEach((draftId: string, messageId: string) => {
      associations.push(JSON.stringify([messageId, draftId]));
    });
    associations.sort();
    const critical = JSON.stringify([taskId, frozen.toString(), JSON.stringify(identities),
      JSON.stringify(formalIds), JSON.stringify(associations)]);
    if (critical !== this.criticalKey) {
      this.criticalKey = critical;
      this.flush();
      return;
    }
    if (this.contentKey(this.latest) === this.displayedKey) {
      this.cancelPending();
      return;
    }
    if (this.timerId === -1) {
      const generation = this.generation;
      const delay = Math.max(0, 100 - (this.timer.now() - this.lastDisplayAt));
      this.timerId = this.timer.schedule(() => {
        if (this.disposed || generation !== this.generation) {
          return;
        }
        this.timerId = -1;
        this.flush();
      }, delay);
    }
  }

  dispose(): void {
    this.disposed = true;
    this.cancelPending();
    this.latest = null;
  }

  private flush(): void {
    this.cancelPending();
    if (this.latest === null || this.disposed) {
      return;
    }
    this.displayedKey = this.contentKey(this.latest);
    this.lastDisplayAt = this.timer.now();
    this.onDisplay(this.latest);
  }

  private cancelPending(): void {
    this.generation++;
    if (this.timerId !== -1) {
      this.timer.cancel(this.timerId);
      this.timerId = -1;
    }
  }

  private contentKey(display: PreviewDisplay): string {
    return JSON.stringify(display);
  }
}
