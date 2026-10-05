export function previewReplyKey(taskId: string, draftId: string): string {
  return 'preview:' + JSON.stringify([taskId, draftId]);
}

export function formalReplyKey(messageId: string): string {
  return 'message:' + JSON.stringify([messageId]);
}

// Expansion belongs to a reply identity and a Markdown block position, never its text.
@ObservedV2
export class ReplyPresentationState {
  @Trace expandedByReply: Map<string, string[]> = new Map();
  private activeTaskId: string = '';
  private transferred: Set<string> = new Set();

  isExpanded(replyKey: string, blockId: string): boolean {
    return this.expandedByReply.get(replyKey)?.includes(blockId) ?? false;
  }

  setExpanded(replyKey: string, blockId: string, expanded: boolean): void {
    const current = this.expandedByReply.get(replyKey) ?? [];
    if (current.includes(blockId) === expanded) {
      return;
    }
    const next = current.filter((item: string) => item !== blockId);
    if (expanded) {
      next.push(blockId);
    }
    this.replace(replyKey, next);
  }

  retainCodeBlocks(replyKey: string, blockIds: string[]): void {
    const current = this.expandedByReply.get(replyKey);
    if (current === undefined) {
      return;
    }
    const retained = current.filter((item: string) => blockIds.includes(item));
    if (retained.length !== current.length) {
      this.replace(replyKey, retained);
    }
  }

  transfer(taskId: string, draftId: string, messageId: string): boolean {
    this.selectTask(taskId);
    const source = previewReplyKey(taskId, draftId);
    if (this.transferred.has(source)) {
      return false;
    }
    this.transferred.add(source);
    const expanded = this.expandedByReply.get(source);
    if (expanded === undefined) {
      return false;
    }
    const next = new Map(this.expandedByReply);
    next.delete(source);
    next.set(formalReplyKey(messageId), expanded.slice());
    this.expandedByReply = next;
    return true;
  }

  retainPreviews(taskId: string, draftIds: string[]): void {
    this.selectTask(taskId);
    const allowed = draftIds.map((draftId: string) => previewReplyKey(taskId, draftId));
    const next = new Map(this.expandedByReply);
    let changed = false;
    next.forEach((_value: string[], key: string) => {
      if (key.startsWith('preview:') && !allowed.includes(key)) {
        next.delete(key);
        changed = true;
      }
    });
    if (changed) {
      this.expandedByReply = next;
    }
  }

  clear(): void {
    this.expandedByReply = new Map();
    this.transferred.clear();
    this.activeTaskId = '';
  }

  private selectTask(taskId: string): void {
    if (taskId === this.activeTaskId) {
      return;
    }
    this.activeTaskId = taskId;
    this.transferred.clear();
    const next = new Map(this.expandedByReply);
    const taskPrefix = 'preview:' + JSON.stringify([taskId]).slice(0, -1) + ',';
    next.forEach((_value: string[], key: string) => {
      if (key.startsWith('preview:') && !key.startsWith(taskPrefix)) {
        next.delete(key);
      }
    });
    this.expandedByReply = next;
  }

  private replace(replyKey: string, blocks: string[]): void {
    const next = new Map(this.expandedByReply);
    if (blocks.length === 0) {
      next.delete(replyKey);
    } else {
      next.set(replyKey, blocks);
    }
    this.expandedByReply = next;
  }
}
