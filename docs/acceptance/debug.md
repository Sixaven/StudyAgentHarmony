# 调试面板与重置验收

2026-10-05 至 10-06。M1–M3 从响应校验、时间线分页到确认和恢复。保留三个回归场景。

- 工具输出可以是空字符串，标识仍要求非空。
- journal 已存在时继续核对原操作，回执不匹配时不能清除本地状态。
- ViewModel 销毁后不再触发恢复读取。预置旧 pending 和已完成的 journal 后重建 Ability，确认旧请求没有进入新聊天。

最终结果：

- DebugFlow：3 项通过。
- DebugResetReal / manual+script：3 项通过。
- DebugResetReal / langchain+script：3 项通过。
- Hypium：163 项通过；主应用和 ohosTest 编译通过。
- 独立临时库的学习/聊天清理、知识保留和外键检查通过。

使用 API 20 模拟器与脚本模型。未覆盖真机、跨 SDK 或强杀整个进程的全部情形。[构建与报告](../design/chat.md)
