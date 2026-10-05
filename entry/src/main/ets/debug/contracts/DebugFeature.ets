export type DebugFeatureId = 'environment' | 'execution' | 'learning-context' | 'reset-learning';
export interface DebugFeature {
  id: DebugFeatureId;
  title: string;
  control: 'detail' | 'action';
}
export const debugEntries: DebugFeature[] = [
  { id: 'environment', title: '环境与连接', control: 'detail' },
  { id: 'execution', title: '执行记录', control: 'detail' },
  { id: 'learning-context', title: '学习上下文', control: 'detail' },
  { id: 'reset-learning', title: '重置学习数据', control: 'action' },
];
