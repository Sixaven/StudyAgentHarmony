import { describe, expect, it } from '@ohos/hypium';
import { ReplyPreview } from '../../../main/ets/chat/contracts/ChatTask';
import { PreviewDisplay, PreviewRefresh, PreviewTimer } from '../../../main/ets/chat/preview/PreviewRefresh';

interface ScheduledDisplay {
  id: number;
  at: number;
  callback: () => void;
}

class ControlledPreviewTimer implements PreviewTimer {
  private time: number = 0;
  private nextId: number = 0;
  private scheduled: ScheduledDisplay[] = [];
  private cancelled: (() => void)[] = [];

  now(): number {
    return this.time;
  }

  schedule(callback: () => void, delay: number): number {
    const id = ++this.nextId;
    this.scheduled.push({ id: id, at: this.time + delay, callback: callback });
    return id;
  }

  cancel(id: number): void {
    const item = this.scheduled.find((entry: ScheduledDisplay) => entry.id === id);
    if (item !== undefined) {
      this.cancelled.push(item.callback);
    }
    this.scheduled = this.scheduled.filter((entry: ScheduledDisplay) => entry.id !== id);
  }

  advance(milliseconds: number): void {
    const target = this.time + milliseconds;
    this.scheduled.sort((left: ScheduledDisplay, right: ScheduledDisplay) => left.at - right.at);
    let next = this.scheduled[0];
    while (next !== undefined && next.at <= target) {
      this.scheduled = this.scheduled.filter((entry: ScheduledDisplay) => entry.id !== next.id);
      this.time = next.at;
      next.callback();
      this.scheduled.sort((left: ScheduledDisplay, right: ScheduledDisplay) => left.at - right.at);
      next = this.scheduled[0];
    }
    this.time = target;
  }

  deliverCancelledCallbacks(): void {
    this.cancelled.forEach((callback: () => void) => callback());
    this.cancelled = [];
  }
}

function preview(text: string, revision: number, draftId: string = 'draft', order: number = 1): ReplyPreview {
  return { draftId: draftId, order: order, text: text, revision: revision };
}

export default function previewRefreshTest() {
  describe('PreviewRefresh', () => {
    it('deliversTheLatestCumulativeTextEveryHundredMillisecondsDuringContinuousInput', 0, () => {
      const timer = new ControlledPreviewTimer();
      const displays: PreviewDisplay[] = [];
      const refresh = new PreviewRefresh((display: PreviewDisplay) => displays.push(display), timer);
      const commits: Map<string, string> = new Map();
      refresh.update('task', [preview('a', 1)], false, [], commits);
      for (let revision = 2; revision <= 5; revision++) {
        timer.advance(20);
        refresh.update('task', [preview('a'.repeat(revision), revision)], false, [], commits);
      }
      expect(displays.length).assertEqual(1);
      timer.advance(20);
      expect(displays.length).assertEqual(2);
      expect(displays[1].previews[0].text).assertEqual('aaaaa');
      for (let revision = 6; revision <= 9; revision++) {
        timer.advance(20);
        refresh.update('task', [preview('a'.repeat(revision), revision)], false, [], commits);
      }
      timer.advance(20);
      expect(displays.length).assertEqual(3);
      expect(displays[2].previews[0].text).assertEqual('aaaaaaaaa');
    });

    it('showsNewDraftsImmediatelyInOrderAndCancelsAnOlderPendingRefresh', 0, () => {
      const timer = new ControlledPreviewTimer();
      const displays: PreviewDisplay[] = [];
      const refresh = new PreviewRefresh((display: PreviewDisplay) => displays.push(display), timer);
      const commits: Map<string, string> = new Map();
      refresh.update('task', [preview('one', 1)], false, [], commits);
      refresh.update('task', [preview('one updated', 2)], false, [], commits);
      refresh.update('task', [preview('two', 3, 'second', 2), preview('one updated', 2)], false, [], commits);
      expect(displays.length).assertEqual(2);
      expect(displays[1].previews[0].draftId).assertEqual('draft');
      timer.deliverCancelledCallbacks();
      timer.advance(100);
      expect(displays.length).assertEqual(2);
      expect(displays[1].previews.length).assertEqual(2);
    });

    it('commitsDiscardsAndFreezesImmediatelyWithoutRestoringOldBubbles', 0, () => {
      const timer = new ControlledPreviewTimer();
      const displays: PreviewDisplay[] = [];
      const refresh = new PreviewRefresh((display: PreviewDisplay) => displays.push(display), timer);
      const commits: Map<string, string> = new Map();
      refresh.update('task', [preview('one', 1), preview('two', 2, 'second', 2)], false, [], commits);
      refresh.update('task', [preview('one updated', 3), preview('two', 2, 'second', 2)], false, [], commits);
      commits.set('message', 'draft');
      refresh.update('task', [preview('two', 2, 'second', 2)], false, ['message'], commits);
      expect(displays[1].previews.length).assertEqual(1);
      refresh.update('task', [preview('two updated', 4, 'second', 2)], false, ['message'], commits);
      refresh.update('task', [preview('two updated', 4, 'second', 2)], true, ['message'], commits);
      expect(displays[2].frozen).assertTrue();
      refresh.update('task', [], true, ['message'], commits);
      expect(displays[3].previews.length).assertEqual(0);
      timer.deliverCancelledCallbacks();
      timer.advance(100);
      expect(displays.length).assertEqual(4);
    });

    it('copiesInputAndRejectsLateCallbacksAfterTaskChangeOrDisposal', 0, () => {
      const timer = new ControlledPreviewTimer();
      const displays: PreviewDisplay[] = [];
      const refresh = new PreviewRefresh((display: PreviewDisplay) => displays.push(display), timer);
      const commits: Map<string, string> = new Map();
      refresh.update('task-a', [preview('old', 1)], false, [], commits);
      const next = preview('copied', 2);
      refresh.update('task-a', [next], false, [], commits);
      next.text = 'mutated outside';
      timer.advance(100);
      expect(displays[1].previews[0].text).assertEqual('copied');
      refresh.update('task-a', [preview('pending', 3)], false, [], commits);
      refresh.update('task-b', [preview('new task', 1)], false, [], commits);
      expect(displays[2].taskId).assertEqual('task-b');
      refresh.update('task-b', [preview('pending new task', 2)], false, [], commits);
      refresh.dispose();
      timer.deliverCancelledCallbacks();
      timer.advance(100);
      refresh.update('task-b', [preview('after dispose', 3)], false, [], commits);
      expect(displays.length).assertEqual(3);
    });
  });
}
