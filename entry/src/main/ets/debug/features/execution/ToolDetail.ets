import { DebugEventRecord } from '../../contracts/DebugExecution';
import { toolText, copyDebugText } from '../../content/DebugCopy';
@ComponentV2
export struct ToolDetail {
  @Require @Param event: DebugEventRecord;
  @Param chatId: string = '';
  @Local notice: string = '';
  build() {
    Column({ space: 8 }) {
      Text('工具详情').fontSize(18).fontWeight(FontWeight.Medium)
      Text(toolText(this.chatId, this.event)).fontSize(13).copyOption(CopyOptions.LocalDevice)
      Button('复制工具详情').onClick(async () => {
        try {
          await copyDebugText(toolText(this.chatId, this.event));
          this.notice = '已复制工具详情。';
        } catch {
          this.notice = '复制失败，请重试。';
        }
      })
      Text(this.notice).fontSize(12)
    }.alignItems(HorizontalAlign.Start).width('100%').padding(12).backgroundColor('#F3F5F8')
  }
}
