import { ResetController } from './ResetController';
import { ResetState } from './ResetState';
@ComponentV2
export struct ResetConfirm {
  @Require @Param model: ResetController;
  @Require @Param state: ResetState;
  build() {
    Column({ space: 12 }) {
      Text('确认重置学习数据？').fontSize(18).fontWeight(FontWeight.Medium)
      Text('将清除全部聊天、学习会话、步骤、评价、掌握度和复习安排，以及本地草稿、未确认请求和旧调试详情。')
      Text('知识资料、来源、采集记录和配置会保留。')
      Text('执行会先收尾。网络断开后需核对原重置，不能通过再建请求绕过。').fontSize(12)
      Row({ space: 12 }) {
        Button('取消').id('debug-reset-cancel').onClick(() => this.model.cancelConfirmation())
        Button('确认重置').id('debug-reset-confirm').backgroundColor('#BC3838')
          .enabled(!this.state.busy).onClick(() => this.model.confirm())
      }
    }.alignItems(HorizontalAlign.Start).padding(16).width('100%').backgroundColor('#FFF2F2')
  }
}
