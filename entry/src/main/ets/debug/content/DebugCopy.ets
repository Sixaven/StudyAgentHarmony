import { pasteboard } from '@kit.BasicServicesKit';
import {
  DebugTaskRead,
  DebugEventRecord,
  DebugModelCallRead,
  DebugBudget,
} from '../contracts/DebugExecution';
export async function copyDebugText(text: string): Promise<void> {
  if (text.length === 0) {
    throw new Error('没有可复制的调试内容。');
  }
  try {
    const data = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, text);
    await pasteboard.getSystemPasteboard().setData(data);
  } catch {
    throw new Error('复制失败，请重试。');
  }
}
export function executionText(read: DebugTaskRead, events: DebugEventRecord[]): string {
  const task = read.task;
  const lines: string[] = [
    'chatId: ' + read.chatId,
    '读取时间: ' + read.checkedAt,
    '进程: ' + read.serverInstanceId,
    '缓存: ' + read.traceAvailability,
    '记录缺失原因: ' + (read.traceUnavailableReason ?? '无'),
    '截断: ' + read.truncated,
    '丢弃记录数: ' + read.droppedEventCount,
  ];
  if (task !== null) {
    lines.push(
      'taskId: ' + task.taskId,
      'runtimeTaskId: ' + (task.runtimeTaskId ?? '无'),
      '父任务: ' + (task.parentTaskId ?? '无'),
      'revision: ' + task.revision,
      '状态: ' + task.status,
      '结果: ' + (task.outcome ?? '无'),
      '原因: ' + (task.reason ?? '无'),
      '运行原因: ' + (task.runtimeReason ?? '无'),
      '错误: ' + (task.error?.message ?? '无'),
      '可重试: ' + task.canRetry,
    );
  } else {
    lines.push('无任务');
  }
  for (const event of events) {
    lines.push(
      '#' +
        event.eventId +
        ' ' +
        event.occurredAt +
        ' ' +
        event.stage +
        '/' +
        event.kind +
        ' ' +
        event.summary +
        ' 耗时: ' +
        (event.elapsedMs === null ? '未知' : event.elapsedMs + 'ms'),
    );
  }
  return lines.join('\n');
}
export function toolText(chatId: string, event: DebugEventRecord): string {
  const tool = event.tool;
  if (tool === null) {
    return '';
  }
  const lines: string[] = [
    'chatId: ' + chatId,
    'taskId: ' + event.taskId,
    'eventId: ' + event.eventId,
    '发生时间: ' + event.occurredAt,
    '工具: ' + tool.name,
    '参数摘要: ' + tool.inputSummary,
    '校验: ' + tool.validation,
    '结果: ' + (tool.resultStatus ?? '尚无结果'),
    '输出摘要: ' + (tool.outputSummary ?? '尚无输出'),
    '截断: ' + tool.truncated,
    '耗时: ' + (event.elapsedMs === null ? '未知' : event.elapsedMs + 'ms'),
  ];
  for (const item of tool.evidence) {
    lines.push(
      '证据: ' + item.title,
      item.documentVersionId + '/' + item.chunkId,
      '发布时间: ' + (item.publishedAt ?? '未知'),
      item.originalUrl,
    );
  }
  if (tool.evidence.length === 0) {
    lines.push('未返回检索证据；不代表工具成功。');
  }
  return lines.join('\n');
}
export function budgetText(budget: DebugBudget | null): string {
  if (budget === null) {
    return '预算：未记录';
  }
  let unit = '未知';
  if (budget.estimateUnit === 'tokens') {
    unit = 'token';
  } else if (budget.estimateUnit === 'utf8_bytes_with_overhead') {
    unit = '字节（含旧开销）';
  } else if (budget.estimateUnit === 'estimator_units') {
    unit = '自定义估算单位';
  }
  const lines: string[] = [
    '预算估算: ' + budget.estimatedInput + ' / ' + budget.inputLimit + ' ' + unit,
    '估算单位: ' + unit,
    '剩余输入: ' + (budget.inputLimit - budget.estimatedInput) + ' ' + unit,
    '估算器: ' + (budget.estimatorKind ?? '未记录'),
    '裁剪前: ' + (budget.estimatedBeforeTrimming ?? '未知'),
    '证据筛选前: ' + (budget.estimatedBeforeEvidenceSelection ?? '未知'),
    '预留输出: ' + (budget.reservedOutput ?? '未知'),
    '预留协议: ' + (budget.reservedProtocol ?? '未知'),
    '可加总: ' + (budget.componentsAreAdditive ?? '未知'),
    '近似分项: ' + (budget.componentsAreApproximate ?? '未知'),
    '保留: ' + budget.retained.join(', '),
    '移除: ' + budget.removed.join(', '),
  ];
  if (budget.tokenizer !== null && budget.tokenizer !== undefined) {
    lines.push(
      'profile: ' + budget.tokenizer.profile,
      'tokenizer revision: ' + budget.tokenizer.tokenizerRevision,
      'template revision: ' + budget.tokenizer.templateRevision,
      '本地近似估算；实际 usage 由供应商返回。',
    );
  } else {
    lines.push('分词资源: 未提供');
  }
  if (budget.components !== null) {
    for (const name of Object.keys(budget.components)) {
      lines.push('分项 ' + name + ': ' + budget.components[name]);
    }
  }
  for (const selection of budget.evidenceSelection) {
    lines.push('证据选择 ' + selection.callId + ': ' + selection.selected.join(', '));
    for (const skipped of selection.skipped) {
      lines.push('跳过 ' + skipped.id + ': ' + skipped.reason);
    }
  }
  return lines.join('\n');
}
export function modelCallText(read: DebugModelCallRead): string {
  const call = read.call;
  const lines: string[] = [
    'chatId: ' + read.chatId,
    'taskId: ' + read.taskId,
    'callId: ' + call.callId,
    '读取时间: ' + read.checkedAt,
    '进程: ' + read.serverInstanceId,
    '阶段/轮次: ' + call.stage + '/' + call.round,
    '模型: ' + (call.model ?? '未知'),
    '状态: ' + call.status,
    '开始: ' + call.startedAt,
    '结束: ' + (call.finishedAt ?? '未结束'),
    '耗时: ' + (read.elapsedMs === null ? '未知' : read.elapsedMs + 'ms'),
    '拒绝来源: ' + (read.rejectionSource ?? '无'),
    '事实版本: ' + (read.stateVersion ?? '无'),
    budgetText(read.budget),
  ];
  if (read.usage === null) {
    lines.push('实际 usage: 未返回');
  } else {
    lines.push(
      '实际 inputTokens: ' + (read.usage.inputTokens ?? '未知'),
      '实际 outputTokens: ' + (read.usage.outputTokens ?? '未知'),
      '实际 totalTokens: ' + (read.usage.totalTokens ?? '未知'),
    );
  }
  for (const evidence of read.evidence) {
    lines.push(
      '证据: ' + evidence.title,
      evidence.documentVersionId + '/' + evidence.chunkId,
      '发布时间: ' + (evidence.publishedAt ?? '未知'),
      evidence.originalUrl,
    );
  }
  if (read.preview === null) {
    lines.push('输入预览：尚未构造或未捕获。');
  } else {
    const preview = read.preview;
    lines.push(
      '输入来源: ' + preview.source,
      '已提交适配器: ' + preview.submitted,
      '脱敏: ' + preview.redacted,
      '脱敏字段: ' + preview.redactedFields.join(', '),
      '截断: ' + preview.truncated,
      '原 UTF-8 字节: ' + preview.originalBytes,
      '输入预览（纯文本）:',
      preview.text,
    );
  }
  return lines.join('\n');
}
