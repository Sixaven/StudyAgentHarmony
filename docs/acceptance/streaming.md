# 流式展示验收

2026-10-05。

## 模拟入口与设备检查

ChatConfig 明确设为 fake 时，ChatDependencies.fakePresentationScenario 选择流式固定样例，当前为 streaming_multiple；createChatViewModel 的普通调用仍默认 normal。FakeChatService 支持 autoAdvance=false 和 advance() 手动推进，新增 streaming_final_changed 与 streaming_terminal_snapshot。real 模式不返回模拟服务，也不自动降级。

PreviewView 仅在 fake 配置与 -s previewMock true 同时成立时注册。先构建并安装匹配 fake 配置的主 HAP 与 ohosTest HAP，再运行：

~~~powershell
& 'D:/Harmony/IDE/DevEco Studio/sdk/default/openharmony/toolchains/hdc.exe' -t 127.0.0.1:5555 shell 'aa test -b com.example.studyagent -m entry_test -s unittest OpenHarmonyTestRunner -s previewMock true -s timeout 60000 -w 120'
~~~

本轮在源码一致的隔离副本明确启用 fake，真实工程 ChatConfig 保持原有 real 值和地址。测试用例操作前会回到最新；阅读检查再用真实上滑建立阅读意图，验证分页、正文增长和实际键盘 RESIZE 前后的可见消息位置。有限推进清理同时注册在 beforeEach/afterEach，避免某项抛异常后影响下一项。预览气泡和来源按钮使用明确的组件 ID，不以已有历史来源按钮代替新消息检查。

## 本轮实际结果

- 实际工程 Hypium：118 项通过，0 失败、0 错误。保留原协议、停止与恢复断言；两份 streaming 检查改用既有 RecoverySupport.createModel 注入唯一测试编号，解决 SDK UUID 替身导致的请求冲突。
- 实际工程 API 20：default 主 HAP、ohosTest HAP 均构建通过。
- CodeLinter：按现有工程配置扫描主源码，0 错误、0 警告、0 建议，JSON 报告为空。
- 已有 Mate 70 Pro / HarmonyOS 6.0.0.48（API 20）模拟器：5 项通过，0 失败、0 错误。其中新增 PreviewView 3 项覆盖多预览与保存替换、代码展开转移、丢弃替换与正式来源，以及分页/增长/键盘/返回最新；原 Ability 与 ChatFlow 两项保留通过。
- ohosTest 辅助函数仍有 SDK 可抛异常提示，异常由 Hypium 报告；本轮执行无失败。

双引擎真实服务设备复跑与模型冒烟统一见[联合验收](https://github.com/Sixaven/StudyAgent/blob/main/docs/acceptance/streaming.md)。
