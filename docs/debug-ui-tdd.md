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

## M4：恢复边界与 API 20 设备集成（首轮记录，最终结果见末尾）

执行时间：2026-10-05 至 2026-10-06。首轮因外部契约问题暂未标记完成，以下保留当时记录。

先新增销毁恢复、前后台串行核对和取消确认测试，再运行全量脚本。
首轮 161 项中 1 项失败：disposedRecoveryNeverStartsReadsOrChangesChat
期望 false，实际 true。销毁后 recover 仍读取 journal、改变聊天屏障；
入口补上 disposed 检查后，161 项通过。再加入真实联调矛盾 trace DTO 的
只读拒绝检查，最终 162 项全部通过。没有通过放宽协议来规避后端错误。

Mate 70 Pro API 20 模拟器实际执行 DebugFlow 3 项全部通过：

- 键盘打开后进入半屏、进入环境详情并返回，来源明确、草稿保留。
- 查看清除/保留范围，取消不清空，确认重置后草稿清空且可再次输入。
- 执行中进入调试详情，任务继续；返回后草稿保留，来源弹层和调试面板分开。

设备红测逐轮保留：弹层开关动画期间组件尚未重建；半屏自身和内容存在两个 Scroll，
泛型选择器误选系统外层；改为等待动画和内部稳定 ID。诊断暂停只在临时副本中使用，
未保留 30 秒等待。最终 DebugFlow 无失败或错误。

真实设备测试 DebugResetReal 使用独立端口 3187、临时 SQLite、manual 执行器和脚本模型。
3 项中 2 项通过，1 项因后端契约错误失败：

- 已通过：学习生成评价、掌握度及复习后，通过实际页面重置，核对新 chatId、
  UI 草稿和学习事实清空，前后台切换后再次从页面学习。
- 已通过：真实 POST 提交后注入响应丢失；DeviceResetJournal 的实际 Preferences
  保留原意图，重建控制器与存储实例后核对原回执。本地 journal 清理失败保持屏障，
  再核对只做本地收尾，真实 POST 总数保持 1。Ability 终止并重开后仍可输入。
- 待通过：读取真实执行时间线和选择模型调用，在实际页面复制快照及检查提示。
  latest 接口首先返回 available + no_task，前端拒绝，后续复制步骤未执行。
  不宣称这项已通过，也不将控制器重建等同于整个进程被杀后的恢复验收。

后端阻塞已由用户明确交给后端会话处理：
[后端 trace.ts](/D:/VsCode/Project/StudyAgent/src/application/debug/services/trace.ts:62)
中的 cache?.traceUnavailableReason ?? 'no_task' 将合法 null 改成 no_task。
任务缓存可用时 reason 应为 null；无任务才为 unavailable + no_task。
观察到的真实 latest 返回 traceAvailability=available、firstAvailableEventId=1、
traceUnavailableReason=no_task。已保留前端拒绝该矛盾组合的回归测试。

隔离数据库只读核对：学习会话/步骤/掌握度/复习/历史和聊天消息/请求/任务均为 0；
topics、knowledge_documents、knowledge_chunks 各保留 1 条，重置回执 2 条；
foreign_key_check 无错误。没有对正常运行目录的数据作重置。

最终单元、主应用和 ohosTest 构建通过。结果仅覆盖 API 20 模拟器、manual+script
和上述机制；不代表真机、真实模型教学质量、langchain 或进程强杀边界全部验收。
个人 ChatConfig 始终保留，临时应用安装在结束时恢复为原项目配置的应用包。

主要日志位于 .test/debug-ui（忽略的本地执行产物）：
m4-red.log、m4-green.log、m4-unit-final.log、m4-device-fake-red.log、
m4-device-fake2.log 至 m4-device-fake5.log、m4-device-layout.log、
m4-device-fake-green.log、m4-device-real-red.log、m4-device-real2.log、
m4-device-real3.log、m4-isolated-db.log、m4-main-final.log、m4-ohosTest-final.log。
临时隔离副本目录记录在 m4-directory.txt；设备类注册在 ohosTest/List.test.ets，
通过 debugMock=true 或 debugReal=true 显式启用，真实测试要求隔离地址 :3187/api/v1。

### M4 最终收尾

后端会话已修复 available + no_task 的矛盾，前端保持原契约校验。
重跑 manual 实际设备 3 项通过。随后 LangChain 长快照红测在复制按钮处得到 null：
操作放在长正文后，需要滚过全部构造输入。将复制按钮和提示放到正文前，
两个执行器均重新通过实际读取、选择调用和剪贴板复制检查。

补齐 lateAcceptedHttpCannotRestoreOldChatAfterReset：后端已接受旧发送但 HTTP
结果尚未返回时完成重置；释放旧响应后，chatId、消息、任务、pending 和新草稿
均保留新会话状态。最终 Hypium 163 项全部通过。

补齐设备启动恢复：把已完成重置的原 journal 和旧 chatId 的 pending 同时写入
真实 Preferences；终止并重建 Ability 后，journal 和旧 pending 已清除，
服务端仍是重置后的 chatId，旧发送没有进入新会话，输入重新可用。
这项由应用实际 bootstrap 恢复入口执行，而非只重建测试控制器。

最终结果：

- DebugFlow：3 项通过。
- DebugResetReal / manual+script：3 项通过。
- DebugResetReal / langchain+script：3 项通过。
- Hypium：163 项通过；主应用和 ohosTest 编译通过。
- 独立临时库的学习/聊天清理、知识保留和外键检查通过。

完成日志：m4-http-unit-final.log、m4-device-fake-green.log、
m4-device-manual-boot-green.log、m4-device-langchain-boot-green.log、
m4-final-db.log、m4-copy-final-main.log、m4-device-final-build.log。
LangChain 的复制红测见 m4-device-real-langchain.log；对应修复绿测及启动整合
见 m4-device-langchain-green.log、m4-device-langchain-boot-green.log。

M4 前端任务已完成，随独立 Git 提交收尾。后端修复由后端会话负责，
未混入前端提交。以上验收为 API 20 模拟器和两个执行器的脚本模型协议/持久化检查，
不代表真实模型教学质量、真机、跨 SDK 或强杀整个进程的全部边界已验收。
