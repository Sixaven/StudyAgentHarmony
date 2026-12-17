# Token 预算兼容

调试预算接入 tokens/model_tokenizer 和可选 tokenizer 身份（profile、tokenizerRevision、
templateRevision）。旧字节、injected 记录和缺失/null 身份仍可读；非法枚举/身份字段返回
协议错误，不将未知单位当作 token。展示与复制包含明确单位、剩余输入和资源版本；实际
usage 未返回/未知分项保留未知，不从本地估算补值。ModelCallView 复用既有 budgetText。

调试协议仍为 1.0。先部署兼容客户端，再启用后端计量。[后端方案](https://github.com/Sixaven/StudyAgent/blob/main/docs/design/token-budget.md)
