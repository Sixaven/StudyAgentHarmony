export interface PendingOperation {
  kind: 'send' | 'retry' | 'stop';
  expectedChatId: string | null;
  requestId: string;
  text: string;
  taskId: string;
}

// This journal contains only one unconfirmed write, never authoritative chat facts.
export interface PendingRequestStore {
  read(): PendingOperation | null;
  save(operation: PendingOperation): void;
  clear(): void;
}

export class MemoryPendingRequestStore implements PendingRequestStore {
  private operation: PendingOperation | null = null;

  constructor(initial: PendingOperation | null = null) {
    this.operation = initial;
  }

  read(): PendingOperation | null {
    return this.operation;
  }

  save(operation: PendingOperation): void {
    if (operation.expectedChatId === null || operation.expectedChatId.length === 0) {
      throw new Error('新请求必须绑定聊天身份。');
    }
    this.operation = operation;
  }

  clear(): void {
    this.operation = null;
  }
}
