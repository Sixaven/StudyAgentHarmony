import { ExecutionViewModel, ExecutionState } from './ExecutionViewModel';
import { DebugEventRecord, DebugModelCallIndex } from '../../contracts/DebugExecution';
import { executionText, copyDebugText } from '../../content/DebugCopy';
import { ToolDetail } from './ToolDetail';
@ComponentV2
export struct ExecutionView {
  @Require @Param model: ExecutionViewModel;
  @Require @Param state: ExecutionState;
  @Param resume: boolean = false;
  @Event onCall: (taskId: string, callId: string) => void = () => {};
  @Local selectedEventId: number = -1;
  @Local copyNotice: string = '';
  aboutToAppear(): void {
    if (!this.resume || this.state.read === null) {
      this.model.open();
    } else {
      this.model.refresh();
    }
  }
  build() {
    Scroll() {
      Column({ space: 12 }) {
        Row({ space: 12 }) {
          Button('刷新此任务').enabled(!this.state.loading).onClick(() => this.model.refresh())
          Button('最近任务').enabled(!this.state.loading).onClick(() => this.model.open())
        }
        Text(this.state.notice).fontColor('#BC3838')
        if (this.state.stale) {
          Text('显示上次成功读取的旧值。').fontColor('#BC3838')
        }
        if (this.state.read !== null) {
          Text(executionText(this.state.read, [])).fontSize(13).copyOption(CopyOptions.LocalDevice)
          Text('时间线读取：' + (this.state.eventsCheckedAt ?? '未读取'))
          Text('记录截断：' + this.state.eventsTruncated + '；丢弃数：' + this.state.droppedEventCount)
          ForEach(this.state.events, (event: DebugEventRecord) => {
            Column({ space: 6 }) {
              Text('#' + event.eventId + ' ' + event.stage + '/' + event.kind)
              Text(event.occurredAt + ' · ' + event.summary).fontSize(13)
              Text('runtimeTaskId：' + (event.runtimeTaskId ?? '无') + '；耗时：' +
                (event.elapsedMs === null ? '未知' : event.elapsedMs + 'ms')).fontSize(12)
              if (event.tool !== null) {
                Button('工具详情').onClick(() => {
                  this.selectedEventId = this.selectedEventId === event.eventId ? -1 : event.eventId;
                })
                if (this.selectedEventId === event.eventId) {
                  ToolDetail({ event: event, chatId: this.state.read?.chatId ?? '' })
                }
              }
            }.alignItems(HorizontalAlign.Start).width('100%').padding(12).backgroundColor('#F3F5F8')
          }, (event: DebugEventRecord) => event.eventId.toString())
          Button(this.state.loading ? '读取中…' : '下一页').enabled(this.state.hasMore && !this.state.loading)
            .onClick(() => this.model.loadMore())
          Text(this.state.read.modelCallsTruncated ? '调用索引已截断，只列出仍可读取的调用。' : '可读取模型调用')
          ForEach(this.state.read.modelCalls, (call: DebugModelCallIndex) => {
            Button(call.stage + ' / ' + call.round + ' · ' + call.status + ' · ' + call.callId)
              .onClick(() => {
                const taskId = this.state.read?.task?.taskId;
                if (taskId !== undefined) {
                  this.onCall(taskId, call.callId);
                }
              })
          }, (call: DebugModelCallIndex) => call.callId)
          Button('复制已读取记录').onClick(async () => {
            const read = this.state.read;
            if (read === null) {
              return;
            }
            try {
              await copyDebugText(executionText(read, this.state.events));
              this.copyNotice = '已复制有限调试记录。';
            } catch {
              this.copyNotice = '复制失败，请重试。';
            }
          })
          Text(this.copyNotice).fontSize(12)
        } else {
          Text(this.state.loading ? '读取中…' : '尚未取得任务摘要。')
        }
      }.alignItems(HorizontalAlign.Start).width('100%').padding(12)
    }.layoutWeight(1).width('100%')
  }
}
