import { getResetController } from '../bootstrap/DebugDependencies';
import { getChatViewModel } from '../../chat/bootstrap/ChatDependencies';
import { ResetController } from '../features/reset/ResetController';
import { ResetState } from '../features/reset/ResetState';
import { ResetConfirm } from '../features/reset/ResetConfirm';
import { debugEntries, DebugFeature } from '../contracts/DebugFeature';
import { DebugState } from '../state/DebugState';
import { DebugViewModel } from '../state/DebugViewModel';
import { DebugRow } from './DebugRow';
@ComponentV2
export struct DebugSheet {
  @Require @Param model: DebugViewModel;
  @Require @Param state: DebugState;
  private controller: ResetController = getResetController();
  @Local reset: ResetState = this.controller.state;
  aboutToAppear(): void {
    this.controller.setVisible(true);
  }
  aboutToDisappear(): void {
    this.controller.setVisible(false);
  }
  private canReset(): boolean {
    return this.reset.hasIntent || (this.state.capabilities?.resetLearning === true &&
      getChatViewModel().state.chatId !== null && !getChatViewModel().state.resetBarrier);
  }
  private actionLabel(): string {
    if (this.reset.phase === 'local_cleanup') {
      return '完成本地清理';
    }
    return this.reset.hasIntent ? '重新核对' : '清除';
  }
  private summary(feature: DebugFeature): string {
    if (feature.id === 'environment') {
      return this.state.environmentSummary;
    }
    if (feature.id === 'execution') {
      return this.state.executionSummary;
    }
    if (feature.id === 'learning-context') {
      return this.state.learningSummary;
    }
    return this.reset.notice || (this.canReset() ? '清除全部学习数据及本地状态' : '请先在环境详情检查兼容性');
  }
  build() {
    Column() {
      Row() {
        Text('调试').fontSize(20).fontWeight(FontWeight.Medium)
        Blank()
        Button('关闭').onClick(() => this.model.close())
      }.padding(16).width('100%')
      Scroll() {
        Column() {
          ForEach(debugEntries, (entry: DebugFeature) => {
            if (entry.control === 'action') {
              Divider().margin({ top: 16 })
            }
            DebugRow({ feature: entry, summary: this.summary(entry),
              available: entry.control === 'detail' || this.canReset(), actionLabel: this.actionLabel(),
              onSelect: () => {
                if (entry.control === 'detail') {
                  this.model.openDetail(entry.id);
                } else if (this.reset.hasIntent) {
                  this.controller.reconcile();
                } else {
                  this.controller.offerConfirmation();
                }
              } })
          }, (entry: DebugFeature) => entry.id)
          if (this.reset.confirmationVisible) {
            ResetConfirm({ model: this.controller, state: this.reset })
          }
        }
      }.id('debug-list-scroll').layoutWeight(1).width('100%')
      Text(this.state.notice).fontSize(12).fontColor('#657084')
    }.width('100%').height('100%').backgroundColor('#FFFFFF')
  }
}
