import { getDebugFeatureModels, getResetController } from '../bootstrap/DebugDependencies';
import { getChatViewModel } from '../../chat/bootstrap/ChatDependencies';
import { ResetController } from '../features/reset/ResetController';
import { ResetState } from '../features/reset/ResetState';
import { EnvironmentState } from '../features/environment/EnvironmentViewModel';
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
  @Local environment: EnvironmentState = getDebugFeatureModels().environment.state;
  aboutToAppear(): void {
    this.controller.setVisible(true);
  }
  aboutToDisappear(): void {
    this.controller.setVisible(false);
  }
  private canReset(): boolean {
    const chat = getChatViewModel().state;
    return this.model.canReset(chat.chatId, chat.resetBarrier, this.reset.hasIntent, this.reset.busy);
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
    if (this.reset.notice) {
      return this.reset.notice;
    }
    if (this.environment.loading) {
      return '正在检查环境与协议…';
    }
    if (!this.environment.compatible) {
      return '环境检查未通过，请重试';
    }
    if (getChatViewModel().state.chatId === null) {
      return '等待确认当前聊天';
    }
    return this.canReset() ? '清除全部学习数据及本地状态' : '重置屏障生效中';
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
        }
      }.id('debug-list-scroll').layoutWeight(1).width('100%')
      if (this.environment.loading) {
        Text('正在检查环境与协议…').id('debug-environment-checking').fontSize(12).padding(8)
      } else if (!this.environment.compatible) {
        Text(this.environment.notice || '环境检查未完成').fontSize(12).fontColor('#BC3838')
        Button('重试环境检查').id('debug-environment-retry')
          .onClick(() => { getDebugFeatureModels().environment.refresh(); })
      }
      Text(this.state.notice).fontSize(12).fontColor('#657084')
    }.width('100%').height('100%').backgroundColor('#FFFFFF')
  }
}
