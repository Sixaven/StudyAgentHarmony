import { DebugState } from '../state/DebugState';
import { DebugViewModel } from '../state/DebugViewModel';
import { getDebugFeatureModels, showDebugModelCall, DebugFeatureModels } from '../bootstrap/DebugDependencies';
import { chatConfiguration } from '../../chat/bootstrap/ChatConfig';
import { EnvironmentView } from '../features/environment/EnvironmentView';
import { EnvironmentState } from '../features/environment/EnvironmentViewModel';
import { ExecutionView } from '../features/execution/ExecutionView';
import { ExecutionState } from '../features/execution/ExecutionViewModel';
import { LearningContextView } from '../features/learning-context/LearningContextView';
import { LearningContextState } from '../features/learning-context/LearningContextViewModel';
import { ModelCallState } from '../features/learning-context/ModelCallViewModel';
@ComponentV2
export struct DebugDetailHost {
  @Require @Param model: DebugViewModel;
  @Require @Param state: DebugState;
  private features: DebugFeatureModels = getDebugFeatureModels();
  @Local environment: EnvironmentState = this.features.environment.state;
  @Local execution: ExecutionState = this.features.execution.state;
  @Local learning: LearningContextState = this.features.learning.state;
  @Local calls: ModelCallState = this.features.calls.state;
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
    Column({ space: 12 }) {
      Row() {
        Button('返回').onClick(() => this.model.back())
        Text(this.title()).fontSize(20).margin({ left: 12 })
        Blank()
      }.width('100%')
      Text(chatConfiguration.mode === 'fake' ? '模拟调试数据' : '真实服务查询；模型模式以服务端为准')
        .fontSize(12).fontColor('#657084')
      if (this.state.detail === 'environment') {
        EnvironmentView({ model: this.features.environment, state: this.environment })
      } else if (this.state.detail === 'execution') {
        ExecutionView({ model: this.features.execution, state: this.execution, resume: this.state.returning, onCall: showDebugModelCall })
      } else if (this.state.detail === 'learning-context') {
        LearningContextView({ model: this.features.learning, state: this.learning,
          calls: this.features.calls, callState: this.calls, fromExecution: this.state.returnDetail === 'execution' })
      }
    }.padding(20).width('100%').height('100%').backgroundColor('#FFFFFF')
  }
}
