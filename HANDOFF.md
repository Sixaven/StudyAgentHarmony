# HarmonyOS 客户端交接

2026-12-17

## 当前进度

- 两端 [docs](docs/README.md) 已按四阶段整理。
- 调试页已兼容 Token 预算、分词器身份和旧字节记录（`a308f09`）。
- 联调脚本已从 docs/testing 迁至 [scripts/testing](scripts/testing/)，开发说明已同步。

## 跨仓库联调

[后端](https://github.com/Sixaven/StudyAgent) 在 `ce61556` 接入预算展示，`25279e6` 同步脚本路径。
升级旧环境时先部署兼容客户端，再启动新后端。

## 验证与下一步

本次仅核对文档链接和命令，未重跑历史验收。

[预算验收](docs/acceptance/token-budget.md)记录了预算改动的 Hypium 和 API 20 构建结果。
该轮尚未在设备上核对预算展示。尚未指定下一项开发任务。
