import { debugEntries, DebugFeature } from '../contracts/DebugFeature';
import { DebugState } from '../state/DebugState';
import { DebugViewModel } from '../state/DebugViewModel';
import { DebugRow } from './DebugRow';
@ComponentV2
export struct DebugSheet {
  @Require @Param model: DebugViewModel;
  @Require @Param state: DebugState;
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
    return '尚未接入，不能执行';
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
              available: entry.control === 'detail',
              onSelect: () => this.model.openDetail(entry.id) })
          }, (entry: DebugFeature) => entry.id)
        }
      }.layoutWeight(1).width('100%')
      Text(this.state.notice).fontSize(12).fontColor('#657084')
    }.width('100%').height('100%').backgroundColor('#FFFFFF')
  }
}
