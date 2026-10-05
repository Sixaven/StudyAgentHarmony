import { DebugServiceError } from '../contracts/DebugService';
export function readError(error: Error): string {
  if (error instanceof DebugServiceError) {
    return error.code + '：' + error.message;
  }
  return '读取失败，请重试。';
}
export function scopeError(): DebugServiceError {
  return new DebugServiceError('protocol_error', '响应不属于当前聊天或选中的记录。');
}
