import { ChatTransport, HttpReply } from '../../chat/transport/RcpTransport';
import { DebugService, DebugServiceError } from '../contracts/DebugService';
import {
  DebugEnvironment,
  DebugLearningContext,
  DebugResetRequest,
  DebugResetCompleted,
  DebugResetReceipt,
} from '../contracts/DebugData';
import { DebugTaskRead, DebugEventPage, DebugModelCallRead } from '../contracts/DebugExecution';
import { json, obj, str, int, invalid, environment, learningContext } from './DebugValidation';
import { taskRead, eventPage, modelCall } from './DebugTraceValidation';
import { completed, receipt } from './DebugResetValidation';

export class DebugApi implements DebugService {
  private transport: ChatTransport;
  constructor(transport: ChatTransport) {
    this.transport = transport;
  }
  private async read(
    method: 'GET' | 'POST',
    path: string,
    body?: string,
    running: boolean = false,
  ): Promise<HttpReply> {
    let reply: HttpReply;
    try {
      reply = await this.transport.request(method, path, body);
    } catch {
      throw new DebugServiceError(
        'network_error',
        '无法确认调试请求结果，请重新核对。',
        0,
        method === 'POST',
      );
    }
    if (reply.status !== 200 && !(running && reply.status === 202)) {
      const error = obj(json(reply.body)['error']);
      throw new DebugServiceError(
        str(error['code'], true),
        str(error['message'], true),
        reply.status,
        method === 'POST' && reply.status >= 500,
      );
    }
    return reply;
  }
  private async data(path: string): Promise<Object> {
    const reply = await this.read('GET', path);
    return obj(json(reply.body)['data']);
  }
  async environment(): Promise<DebugEnvironment> {
    return environment(await this.data('/debug/environment'));
  }
  async latestTask(): Promise<DebugTaskRead> {
    return taskRead(await this.data('/debug/tasks/latest'));
  }
  async task(taskId: string): Promise<DebugTaskRead> {
    return taskRead(await this.data('/debug/tasks/' + encodeURIComponent(taskId)), taskId);
  }
  async events(taskId: string, after: number = 0, limit: number = 50): Promise<DebugEventPage> {
    int(after);
    int(limit);
    if (limit === 0 || limit > 100) {
      throw invalid();
    }
    const path =
      '/debug/tasks/' + encodeURIComponent(taskId) + '/events?after=' + after + '&limit=' + limit;
    return eventPage(await this.data(path), taskId, after, limit);
  }
  async learningContext(): Promise<DebugLearningContext> {
    return learningContext(await this.data('/debug/learning-context'));
  }
  async modelCall(taskId: string, callId: string): Promise<DebugModelCallRead> {
    const path =
      '/debug/tasks/' + encodeURIComponent(taskId) + '/model-calls/' + encodeURIComponent(callId);
    return modelCall(await this.data(path), taskId, callId);
  }
  async reset(request: DebugResetRequest): Promise<DebugResetCompleted> {
    const reply = await this.read('POST', '/debug/reset-learning', JSON.stringify(request));
    return completed(obj(json(reply.body)['data']), request.requestId, request.expectedChatId);
  }
  async resetReceipt(requestId: string, expectedChatId: string): Promise<DebugResetReceipt> {
    const reply = await this.read(
      'GET',
      '/debug/reset-learning/requests/' + encodeURIComponent(requestId),
      undefined,
      true,
    );
    return receipt(obj(json(reply.body)['data']), reply.status, requestId, expectedChatId);
  }
}
