import { DebugState } from '../state/DebugState';
import { DebugViewModel } from '../state/DebugViewModel';
@ComponentV2
export struct DebugDetailHost {
  @Require @Param model: DebugViewModel;
  @Require @Param state: DebugState;
  private title(): string {
    if (this.state.detail === 'environment') {
      return '环境与连接';
    }
    if (this.state.detail === 'execution') {
      return '执行记录';
    }
    return '学习上下文';
  }
  build() {
    Column({ space: 16 }) {
      Row() {
        Button('返回').onClick(() => this.model.back())
        Text(this.title()).fontSize(20).margin({ left: 12 })
        Blank()
      }.width('100%')
      Text('详情功能尚未接入。').fontSize(16)
      Blank()
    }.padding(20).width('100%').height('100%').backgroundColor('#FFFFFF')
  }
}
