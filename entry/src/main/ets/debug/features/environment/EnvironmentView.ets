import { EnvironmentViewModel, EnvironmentState } from './EnvironmentViewModel';
@ComponentV2
export struct EnvironmentView {
  @Require @Param model: EnvironmentViewModel;
  @Require @Param state: EnvironmentState;
  aboutToAppear(): void {
    this.model.refresh();
  }
  build() {
    Scroll() {
      Column({ space: 12 }) {
        Text('本地连接配置').fontSize(18).fontWeight(FontWeight.Medium)
        Text('通信：' + (this.model.configuration.mode === 'fake' ? '模拟服务' : '真实 HTTP'))
        Text('地址：' + (this.model.configuration.baseUrl || '模拟不访问后端'))
        Text('请求超时：' + this.model.configuration.requestTimeoutMs + 'ms')
        Text('流空闲超时：' + this.model.configuration.streamIdleTimeoutMs + 'ms')
        Divider()
        Button(this.state.loading ? '检查中…' : '检查连接').enabled(!this.state.loading)
          .onClick(() => this.model.refresh())
        Text('本次客户端检查：' + (this.state.attemptedAt ?? '未检查'))
        Text('往返耗时：' + (this.state.latencyMs === null ? '未检查' : this.state.latencyMs + 'ms'))
        Text(this.state.notice).fontColor('#BC3838')
        if (this.state.stale) {
          Text('以下是上一次成功检查的旧值。').fontColor('#BC3838')
        }
        if (this.state.data !== null) {
          Text('服务端实际环境').fontSize(18).fontWeight(FontWeight.Medium)
          Text('读取时间：' + this.state.data.checkedAt)
          Text('进程实例：' + this.state.data.serverInstanceId)
          Text('服务模式：' + this.state.data.serviceMode)
          Text('执行器：' + (this.state.data.engine ?? '无执行器（read）'))
          Text('模型：' + (this.state.data.model ?? '无模型'))
          Text('聊天协议：' + this.state.data.protocolVersion + '；调试协议：' + this.state.data.debugProtocolVersion)
          Text('新执行能力：' + this.state.data.capabilities.execution)
          Text(this.state.data.serviceMode === 'script' ? '脚本模型检查不代表真实模型验收。' : '')
        } else {
          Text('尚未取得服务端环境。')
        }
      }.alignItems(HorizontalAlign.Start).width('100%').padding(12)
    }.layoutWeight(1).width('100%')
  }
}
