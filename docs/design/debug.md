# 调试面板与重置

展示环境、任务时间线、学习事实和模型调用。翻页期间 instanceId 变化时从第一页重读一次，持续变化则提示。任务不存在时清除旧选择并核对最新任务。按[调试契约](https://github.com/Sixaven/StudyAgent/blob/main/docs/design/debug-api.md)校验版本、作用域和可空字段。预算显示见[计量兼容](token-budget.md)。

## 重置中断后怎样恢复

确认后先保存 reset journal，持久化失败则不发送。写屏障覆盖聊天写操作。响应丢失时用原 requestId 核对回执。核对身份后清理旧 pending 和草稿，替换聊天状态，隔离迟到响应。回执异常或清理失败时保留 journal 与屏障。

启动和恢复前台时串行核对，视图销毁后停止更新。隐藏调试入口也需要完成恢复。见[验收](../acceptance/debug.md)。
