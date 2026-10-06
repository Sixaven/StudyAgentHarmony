import { ResetController } from './ResetController';
import { ResetState } from './ResetState';
@ComponentV2
export struct ResetConfirm {
  @Require @Param model: ResetController;
  @Require @Param state: ResetState;
  @Require @Param allowed: boolean;
  build() {
    Stack({ alignContent: Alignment.Center }) {
      Scroll() {
        Column({ space: 12 }) {
          Text('确认重置学习数据？').fontSize(18).fontWeight(FontWeight.Medium)
          Text('将清除全部聊天、学习会话、步骤、评价、掌握度和复习安排，以及本地草稿、未确认请求和旧调试详情。')
          Text('知识资料、来源、采集记录和配置会保留。')
          Text('执行会先收尾。网络断开后需核对原重置，不能通过再建请求绕过。').fontSize(12)
          if (this.state.notice) {
            Text(this.state.notice).fontSize(12).fontColor('#BC3838')
          }
          Row({ space: 12 }) {
            Button('取消').id('debug-reset-cancel').onClick(() => this.model.cancelConfirmation())
            Button('确认重置').id('debug-reset-confirm').backgroundColor('#BC3838')
              .enabled(this.allowed && !this.state.busy).onClick(() => {
                if (this.allowed) {
                  this.model.confirm();
                }
              })
          }
        }.alignItems(HorizontalAlign.Start).padding(20).width('100%')
      }.id('debug-reset-dialog').width('88%')
        .constraintSize({ maxWidth: 420, maxHeight: '80%' })
        .backgroundColor('#FFFFFF').borderRadius(16)
    }.width('100%').height('100%').backgroundColor('#66000000')
  }
}
