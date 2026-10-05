import { LearningContextViewModel, LearningContextState } from './LearningContextViewModel';
import { ModelCallViewModel, ModelCallState } from './ModelCallViewModel';
import { ModelCallView } from './ModelCallView';
@ComponentV2
export struct LearningContextView {
  @Require @Param model: LearningContextViewModel;
  @Require @Param state: LearningContextState;
  @Require @Param calls: ModelCallViewModel;
  @Require @Param callState: ModelCallState;
  @Param fromExecution: boolean = false;
  aboutToAppear(): void {
    this.model.refresh();
    if (!this.fromExecution || this.callState.taskId === null) {
      this.calls.latest();
    }
  }
  build() {
    Scroll() {
      Column({ space: 12 }) {
        Text('当前已保存学习事实').fontSize(18).fontWeight(FontWeight.Medium)
        Button(this.state.loading ? '读取中…' : '刷新当前事实').enabled(!this.state.loading)
          .onClick(() => this.model.refresh())
        Text(this.state.notice).fontColor('#BC3838')
        if (this.state.stale) {
          Text('以下是上一次成功读取的事实摘要。').fontColor('#BC3838')
        }
        if (this.state.data !== null) {
          Text('chatId：' + this.state.data.chatId)
          Text('读取时间：' + this.state.data.checkedAt)
          Text('事实版本：' + (this.state.data.stateVersion ?? '无当前会话'))
          if (this.state.data.learning === null) {
            Text('当前没有学习会话。')
          } else {
            Text('主题：' + this.state.data.learning.session.topicName)
            Text('topicId：' + this.state.data.learning.session.topicId)
            Text('sessionId：' + this.state.data.learning.session.sessionId)
            Text('状态：' + this.state.data.learning.session.status)
            Text('可用时间：' + this.state.data.learning.session.availableMinutes + ' 分钟')
            Text('目标摘要：' + this.state.data.learning.session.goal)
            if (this.state.data.learning.currentStep !== null) {
              Text('当前步骤：' + this.state.data.learning.currentStep.stepId + ' / ' +
                this.state.data.learning.currentStep.sequence)
              Text('类型/状态：' + this.state.data.learning.currentStep.kind + '/' +
                this.state.data.learning.currentStep.status)
              Text('已保存评价：' + this.state.data.learning.currentStep.hasEvaluation)
              Text(this.state.data.learning.currentStep.content).copyOption(CopyOptions.LocalDevice)
            } else {
              Text('尚无当前步骤。')
            }
            Text('掌握度：' + (this.state.data.learning.mastery?.level ?? '未建立'))
            Text('最后学习：' + (this.state.data.learning.mastery?.lastLearnedAt ?? '无'))
            Text('掌握度更新时间：' + (this.state.data.learning.mastery?.updatedAt ?? '无'))
            if (this.state.data.learning.pendingReview !== null) {
              Text('待复习：' + this.state.data.learning.pendingReview.reviewTaskId)
              Text('复习时间：' + this.state.data.learning.pendingReview.dueAt)
              Text('安排原因：' + this.state.data.learning.pendingReview.reason)
            } else {
              Text('无 pending 复习任务。')
            }
            Text(this.state.data.learning.truncated ? '学习摘要已截断。' : '学习摘要未截断。')
          }
        } else {
          Text(this.state.loading ? '读取中…' : '尚未取得当前事实；读取失败不代表首次使用。')
        }
        Divider().margin({ top: 16, bottom: 16 })
        ModelCallView({ model: this.calls, state: this.callState })
      }.alignItems(HorizontalAlign.Start).width('100%').padding(12)
    }.id('debug-learning-scroll').layoutWeight(1).width('100%')
  }
}
