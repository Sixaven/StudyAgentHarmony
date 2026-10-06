import { describe, it, expect } from '@ohos/hypium';
import { modelCall } from '../../../main/ets/debug/transport/DebugTraceValidation';
import { modelCallText } from '../../../main/ets/debug/content/DebugCopy';
import { scriptCall } from '../../../main/ets/debug/demo/DebugFixtures';
import { DebugServiceError } from '../../../main/ets/debug/contracts/DebugService';
import { DebugModelCallRead } from '../../../main/ets/debug/contracts/DebugExecution';

function read(unit: string, kind: string, identity: string = ''): DebugModelCallRead {
  const raw: Record<string, Object> = JSON.parse(JSON.stringify(scriptCall('chat')));
  raw['budget'] = JSON.parse(
    '{"estimatedInput":12,"inputLimit":11264,"removed":[],"retained":[],"estimatedBeforeTrimming":null,"estimatedBeforeEvidenceSelection":null,"reservedOutput":4096,"reservedProtocol":1024,"estimateUnit":"' +
      unit +
      '","estimatorKind":"' +
      kind +
      '","componentsAreAdditive":false,"componentsAreApproximate":true,"components":null,"evidenceSelection":[]' +
      identity +
      '}',
  );
  return modelCall(raw, 'fake-task', 'fake-call');
}
function rejected(unit: string, kind: string, identity: string = ''): boolean {
  try {
    read(unit, kind, identity);
    return false;
  } catch (error) {
    return error instanceof DebugServiceError && error.code === 'protocol_error';
  }
}
const identity: string =
  ',"tokenizer":{"profile":"deepseek-v41-text","tokenizerRevision":"fixed-revision","templateRevision":"approximate-v1"}';

export default function tokenBudgetTest() {
  describe('TokenBudget', () => {
    it('parsesTokenIdentityAndPreservesCopyUnits', 0, () => {
      const value = read('tokens', 'model_tokenizer', identity);
      const text = modelCallText(value);
      expect(text.includes('估算单位: token')).assertTrue();
      expect(text.includes('profile: deepseek-v41-text')).assertTrue();
      expect(text.includes('tokenizer revision: fixed-revision')).assertTrue();
      expect(text.includes('template revision: approximate-v1')).assertTrue();
      expect(text.includes('剩余输入: 11252 token')).assertTrue();
    });
    it('keepsOldByteRecordsReadable', 0, () => {
      const text = modelCallText(read('utf8_bytes_with_overhead', 'utf8_bytes_conservative'));
      expect(text.includes('估算单位: 字节（含旧开销）')).assertTrue();
      expect(text.includes('实际 usage: 未返回')).assertTrue();
    });
    it('acceptsMissingAndNullTokenIdentity', 0, () => {
      expect(
        modelCallText(read('tokens', 'model_tokenizer')).includes('分词资源: 未提供'),
      ).assertTrue();
      expect(
        modelCallText(read('tokens', 'model_tokenizer', ',"tokenizer":null')).includes(
          '分词资源: 未提供',
        ),
      ).assertTrue();
    });
    it('rejectsUnknownUnitsAndBrokenIdentity', 0, () => {
      expect(rejected('unknown', 'model_tokenizer')).assertTrue();
      expect(rejected('tokens', 'unknown')).assertTrue();
      expect(rejected('tokens', 'model_tokenizer', ',"tokenizer":{"profile":5}')).assertTrue();
    });
    it('keepsActualUsageSeparateAndUnknownDoesNotBecomeZero', 0, () => {
      const value = read('tokens', 'model_tokenizer', identity);
      expect(modelCallText(value).includes('实际 usage: 未返回')).assertTrue();
      value.usage = { inputTokens: 33, outputTokens: null, totalTokens: null };
      const text = modelCallText(value);
      expect(text.includes('实际 inputTokens: 33')).assertTrue();
      expect(text.includes('实际 outputTokens: 未知')).assertTrue();
      expect(text.includes('实际 totalTokens: 未知')).assertTrue();
    });
  });
}
