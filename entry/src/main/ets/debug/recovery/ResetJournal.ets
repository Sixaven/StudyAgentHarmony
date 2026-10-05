export interface ResetIntent {
  endpoint: string;
  requestId: string;
  expectedChatId: string;
}
export interface ResetJournal {
  read(): ResetIntent | null;
  save(intent: ResetIntent): void;
  clear(): void;
}
export function parseResetIntent(text: string): ResetIntent {
  const value = JSON.parse(text) as Record<string, Object>;
  if (value === null || typeof value !== 'object' || Array.isArray(value)) {
    throw new Error('重置记录无法读取。');
  }
  const endpoint = value['endpoint'];
  const requestId = value['requestId'];
  const expected = value['expectedChatId'];
  if (
    typeof endpoint !== 'string' ||
    endpoint.length === 0 ||
    typeof requestId !== 'string' ||
    requestId.length === 0 ||
    typeof expected !== 'string' ||
    expected.length === 0
  ) {
    throw new Error('重置记录不完整，暂不能恢复普通写入。');
  }
  return {
    endpoint: endpoint as string,
    requestId: requestId as string,
    expectedChatId: expected as string,
  };
}
function copyIntent(intent: ResetIntent): ResetIntent {
  return {
    endpoint: intent.endpoint,
    requestId: intent.requestId,
    expectedChatId: intent.expectedChatId,
  };
}
export class MemoryResetJournal implements ResetJournal {
  private intent: ResetIntent | null = null;
  read(): ResetIntent | null {
    return this.intent === null ? null : copyIntent(this.intent);
  }
  save(intent: ResetIntent): void {
    this.intent = parseResetIntent(JSON.stringify(intent));
  }
  clear(): void {
    this.intent = null;
  }
}
