import { ModelCallViewModel, ModelCallState } from './ModelCallViewModel';
import { DebugModelCallIndex } from '../../contracts/DebugExecution';
import { modelCallText, copyDebugText } from '../../content/DebugCopy';
@ComponentV2
export struct ModelCallView {
  @Require @Param model: ModelCallViewModel;
  @Require @Param state: ModelCallState;
  @Local copyNotice: string = '';
  build() {
    Column({ space: 10 }) {
      Text('模型调用快照（独立于当前学习事实）').fontSize(18).fontWeight(FontWeight.Medium)
      Row({ space: 8 }) {
        Button('刷新指定调用').enabled(!this.state.loading).onClick(() => this.model.refresh())
        Button('最近调用索引').enabled(!this.state.loading).onClick(() => this.model.latest())
      }
      Text('调用索引读取：' + (this.state.indexCheckedAt ?? '按指定调用读取'))
      Text(this.state.indexTruncated ? '调用索引已截断，只展示仍可读取的调用。' : '')
      Text(this.state.notice).fontColor('#BC3838')
      ForEach(this.state.calls, (call: DebugModelCallIndex) => {
        Button(call.stage + ' / ' + call.round + ' · ' + call.callId).onClick(() => {
          if (this.state.taskId !== null) {
            this.model.select(this.state.taskId, call.callId);
          }
        })
      }, (call: DebugModelCallIndex) => call.callId)
      if (this.state.stale) {
        Text('以下为旧调用快照。').fontColor('#BC3838')
      }
      if (this.state.read !== null) {
        Button('复制输入与调用快照').onClick(async () => {
          const read = this.state.read;
          if (read === null) {
            return;
          }
          try {
            await copyDebugText(modelCallText(read));
            this.copyNotice = '已复制脱敏快照；未知用量未作估算。';
          } catch {
            this.copyNotice = '复制失败，请重试。';
          }
        })
        Text(this.copyNotice).fontSize(12)
        Text(modelCallText(this.state.read)).fontSize(13).copyOption(CopyOptions.LocalDevice)
      } else {
        Text(this.state.loading ? '读取调用中…' : '没有已读取的输入预览。')
      }
    }.alignItems(HorizontalAlign.Start).width('100%')
  }
}
