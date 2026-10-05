import { DebugFeatureId } from '../contracts/DebugFeature';
import { DebugCapabilities } from '../contracts/DebugData';
@ObservedV2
export class DebugState {
  @Trace sheetVisible: boolean = false;
  @Trace returning: boolean = false;
  @Trace returnDetail: DebugFeatureId | null = null;
  @Trace detail: DebugFeatureId | null = null;
  @Trace notice: string = '';
  @Trace capabilities: DebugCapabilities | null = null;
  @Trace environmentSummary: string = '未检查';
  @Trace executionSummary: string = '尚未读取';
  @Trace learningSummary: string = '尚未读取';
}
