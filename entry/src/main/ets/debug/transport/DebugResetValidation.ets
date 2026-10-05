import { DebugResetCompleted, DebugResetReceipt } from '../contracts/DebugData';
import { obj, str, one, utc, invalid } from './DebugValidation';
export function completed(
  value: Object,
  requestId: string,
  expectedChatId: string,
): DebugResetCompleted {
  const raw = obj(value);
  one(raw['status'], ['completed']);
  const result: DebugResetCompleted = {
    requestId: str(raw['requestId'], true),
    status: 'completed',
    previousChatId: str(raw['previousChatId'], true),
    chatId: str(raw['chatId'], true),
    completedAt: utc(raw['completedAt']),
  };
  if (
    result.requestId !== requestId ||
    result.previousChatId !== expectedChatId ||
    result.chatId === expectedChatId
  ) {
    throw invalid();
  }
  return result;
}
export function receipt(
  value: Object,
  status: number,
  requestId: string,
  expectedChatId: string,
): DebugResetReceipt {
  if (status === 200) {
    return completed(value, requestId, expectedChatId);
  }
  const raw = obj(value);
  one(raw['status'], ['running']);
  if (
    str(raw['requestId'], true) !== requestId ||
    str(raw['expectedChatId'], true) !== expectedChatId
  ) {
    throw invalid();
  }
  return {
    requestId: requestId,
    expectedChatId: expectedChatId,
    status: 'running',
    phase: one(raw['phase'], ['stopping', 'clearing']) as 'stopping' | 'clearing',
  };
}
