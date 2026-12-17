# Token 预算验收

2026-10-07。按 TDD 先新增 TokenBudget 检查，复现 token 解析拒绝及旧文案断言失败，再接入实现。
最终实际工程 Hypium 175 项通过，0 失败/错误（新增 5 项）；API 20 default 主 HAP 和
entry@ohosTest 测试 HAP 均构建通过。日志在 .test/token-budget/。沿用已有临时 restool
启动重定向，仅构建进程生效，不修改 SDK 或系统设置。没有新增设备视觉验收或真实模型调用。
