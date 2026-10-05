# 调试前端 TDD 实施记录

## M1：公共框架与服务接入

日期：2026-10-05。

先编写 DebugApi.test.ets 与 DebugPanel.test.ets，再运行 Hvigor 的 test 任务。
首轮失败：无法解析 DebugApi、DebugService、DebugViewModel、DebugFeature，编译报告 ERROR:18。
新增实现后修复 ArkTS 构造器属性声明和显式对象投影问题。

补充响应版本、枚举、学习身份、事件作用域/游标及空工具输出测试。
第二个行为红测：acceptsEmptyToolOutputAsKnownText 报 protocol_error，栈定位于
DebugTraceValidation.tool -> nullableString。原因是把可为空字符串的输出误作非空标识。
修复为分别校验 null 和字符串，合法空文本不再被拒绝。

绿色结果：Hypium 131 个用例全部通过，Failure:0、Error:0、Ignore:0；
其中新增调试测试 13 个，原有聊天测试 118 个。assembleHap 应用包编译通过。
真实设备页面交互留到 M4 验证，以上结果不代表已完成设备联调。

执行方式：使用 DevEco Studio 配套 Node/SDK 运行 hvigorw 的模块任务：
`hvigorw --no-daemon --mode module -p product=default -p module=entry@default test`
和同参数的 `assembleHap`。本机 restool DLL 环境使用既有临时构建辅助器运行。
不能只看 Hvigor 的退出码：断言错误可能仍打印 BUILD SUCCESSFUL。
必须核对 `entry/.test/default/intermediates/test/coverage_data/test_result.txt`
中 Failure 和 Error 都为 0，且测试数符合预期。

原始运行日志保存在未跟踪的 `.test/debug-ui/`：
m1-red.log、m1-edge-red.log、m1-green-final.log、m1-assemble-2.log。

## M2：只读详情与模型调用快照

先写 6 个读取行为测试，运行失败：缺少四个详情 ViewModel，ERROR:16。
实现后 137 个用例通过，再先补两个关键失败场景并记录红测：

- 分页期间进程变化：reloadsFirstPageWhenProcessChangesDuringPaging 期望 instance-b，
  实际 instance-a；修复为重新取得指定任务并从 after=0 重读一次，连续变化时停止并提示。
- 旧任务已不存在：clearsMissingTaskAndReadsCurrentLatest 期望 task-b，实际 task-a；
  修复为明确 not_found 后清旧选择、事件及游标，并读取当前 latest。

新增快照复制检查，确认 usage 未返回时不产生虚构的零 tokens，保留脚本与截断提示。
最终 Hypium 140 个用例全部通过；M2 新增 9 个。
环境、执行/工具、学习事实和调用预览详情完成应用包编译；
真实剪贴板交互与设备页面检查仍留到 M4。

原始日志：m2-red.log、m2-cache-red.log、m2-missing-task-red.log、
m2-green-final.log、m2-assemble-final.log（均位于 .test/debug-ui）。

## M3：聊天身份与可恢复重置

先写重置、旧 pending 和聊天写身份测试。首轮失败：缺少 ResetController/ResetJournal，
以及 chatId、resetBarrier、expectedChatId 和旧记录构造能力；身份补充红测 ERROR:38。
先完成协议、journal、屏障、回执和启动恢复门，再运行全量测试并修复 ArkTS 编译问题。

新增边界红测及修复：

- neverOverwritesAnExistingJournalWithANewResetId：期望无 POST，实际 1 次；
  新确认改为先检查既有 journal，沿原意图核对，读取失败也暂停新写。
- resetBarrierDisablesEveryWriteControl：期望不可重试，实际 true；
  补齐 canRetryTask/canRetry 的独立屏障检查，普通读取重试不要求写身份。
- wrongReceiptRemainsUnconfirmedWithoutLocalCleanup 的后续核对仍保留 journal：
  fake 返回了内部回执引用，模拟错响应修改了缓存；改为保存和返回独立回执副本。

最终 Hypium 158 项全部通过，M3 新增 18 项；主应用及重置确认界面编译通过。
覆盖保存失败不 POST、丢响应核对不重发、running/关闭调试、原 ID 继续、本地清理失败、
错回执、stale 意图保留新消息、连接变化、旧 pending/旧版记录、旧订阅和回执幂等。
恢复记录未清除前，写屏障保持；隐藏本地调试入口也不会绕过恢复。
真实 Preferences/设备前后台与隔离后端的完整闭环留到 M4。

原始日志：m3-red.log、m3-identity-red.log、m3-journal-red.log、m3-barrier-red.log、
m3-green-final.log、m3-assemble-final.log（.test/debug-ui）。
