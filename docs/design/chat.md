# HarmonyOS 聊天与联调

从[快速开始](../../README.md)配置模拟服务或真实后端。real 表示连接 HTTP 服务，模型由后端选择。配置错误直接显示。页面由 Index.ets 进入，ChatDependencies 组装服务，ViewModel 协调异步请求，RCP 负责 HTTP/SSE。字段见[聊天契约](https://github.com/Sixaven/StudyAgent/blob/main/docs/design/chat.md)。

## 消息与恢复

- 发送前校验 2000 个 Unicode 码点，保留原文。持久化最小待确认操作和聊天身份。只有匹配 requestId 的用户消息可以确认发送。
- 正式消息按 messageId 去重、sequence 排序。版本只在同一任务内比较。相同正文可来自不同消息。预览替换见[流式展示](streaming.md)。
- 响应丢失先核对原请求。业务失败且服务端允许重试时才创建新请求。停止等待终态。重开恢复未确认操作和已保存事实，未发送草稿不跨进程恢复。
- 助手使用原生 Markdown 子集和代码块，用户内容按普通文本展示。来源弹层与外部浏览器分别验收。

## 构建与测试

以下为 Windows 的 DevEco Studio 6.0、API 20 示例，按实际安装路径、设备 ID 与签名调整。先安装匹配配置的主包，再安装测试包。

```powershell
$env:DEVECO_CLI_STUDIO_PATH = 'D:\Harmony\IDE\DevEco Studio'
devecocli build
devecocli check lint
devecocli run --device '127.0.0.1:5555'
devecocli ui layout --device '127.0.0.1:5555'
```

本地 Hypium 单元测试通过 Studio 自带 Hvigor 执行：

```powershell
$env:DEVECO_SDK_HOME = 'D:\Harmony\IDE\DevEco Studio\sdk'
$env:NODE_HOME = 'D:\Harmony\IDE\DevEco Studio\tools\node'
& 'D:\Harmony\IDE\DevEco Studio\tools\hvigor\bin\hvigorw.bat' --mode module -p product=default -p 'module=entry@default' test
```

检查 entry/.test/default/intermediates/test/coverage_data/test_result.txt 的 Failure、Error 和用例数，构建成功本身不能证明断言通过。真实服务测试先启动后端，fake 模式移除 chatReal 参数。

```powershell
$env:DEVECO_SDK_HOME = 'D:/Harmony/IDE/DevEco Studio/sdk'
$env:NODE_HOME = 'D:/Harmony/IDE/DevEco Studio/tools/node'
& 'D:/Harmony/IDE/DevEco Studio/tools/hvigor/bin/hvigorw.bat' --mode module -p product=default -p 'module=entry@ohosTest' assembleHap
& 'D:/Harmony/IDE/DevEco Studio/sdk/default/openharmony/toolchains/hdc.exe' -t 127.0.0.1:5555 install entry/build/default/outputs/ohosTest/entry-ohosTest-unsigned.hap
& 'D:/Harmony/IDE/DevEco Studio/sdk/default/openharmony/toolchains/hdc.exe' -t 127.0.0.1:5555 shell 'aa test -b com.example.studyagent -m entry_test -s unittest OpenHarmonyTestRunner -s chatReal true -s timeout 60000 -w 60'
```

设备测试单项超时与命令等待时间独立配置。协议及故障模拟脚本见 [scripts/testing](../../scripts/testing/)。重置见[调试面板](debug.md)。
