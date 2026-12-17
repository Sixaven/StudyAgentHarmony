# StudyAgent · HarmonyOS

## 项目简介

[StudyAgent](https://github.com/Sixaven/StudyAgent) 的 HarmonyOS 客户端。在一个持续聊天窗口中学习 AI 工程、Agent 与 AI Coding。

## 核心功能

- 通过消息完成讲解、追问、作答和反馈，支持流式预览、Markdown、代码块及来源查看。
- 支持停止、重试、历史分页和重开恢复。未发送草稿不会跨进程恢复。
- 调试界面可查看执行记录、学习上下文和 Token 预算。重置会清除当前用户的聊天与学习记录。

## 技术架构

ArkTS + ArkUI 状态管理 V2。界面将操作交给 ViewModel，服务层通过 RCP 收发 HTTP 请求与 SSE 事件。
学习动作和正式记录由后端决定。

## 快速开始

用 DevEco Studio 打开仓库根目录并同步依赖，在 HarmonyOS 6.0（API 20）手机模拟器运行 entry。
默认使用模拟服务，可独立体验页面。已验证的 Studio 版本为 6.0.0.858。

联调时先按[后端快速开始](https://github.com/Sixaven/StudyAgent#快速开始)启动脚本模型服务。
客户端的 `real` 只表示连接后端，模型模式由后端选择。

1. 使用模拟器端口转发时，在已配置 hdc 的终端运行 `hdc rport tcp:3000 tcp:3000`。
2. 将 [ChatConfig.ets](entry/src/main/ets/chat/bootstrap/ChatConfig.ets) 中的 `mode` 设为 `real`，
   `baseUrl` 设为 `http://127.0.0.1:3000/api/v1`。未转发时需换成设备可访问的主机地址。
3. 重新构建，发送“学习 Agent”验证连接。

## 目录导航

从 [聊天页](entry/src/main/ets/pages/Index.ets) 进入。主源码下的 [chat](entry/src/main/ets/chat/)
负责聊天交互，[debug](entry/src/main/ets/debug/) 负责调试。联调脚本在 [scripts/testing](scripts/testing/)。

## 开发文档

[文档导航](docs/README.md) · [开发约定](AGENTS.md) · [当前交接](HANDOFF.md)

[聊天联调与构建](docs/design/chat.md) · [调试与重置](docs/design/debug.md)
