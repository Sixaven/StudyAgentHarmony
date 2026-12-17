# 流式展示

同一任务内分别比较任务 revision 与预览 streamRevision。按 draftId 归并累计全文，保留 order，不能把每帧都追加到末尾。正式消息通过 committedDraftId 替换预览，转移代码块展示状态。合并高频刷新，用户向上阅读时保留位置。

丢弃事件只清对应预览。断流先重读快照，解除订阅不会停止服务端任务。终态清空预览，历史只恢复正式成果。见[后端方案](https://github.com/Sixaven/StudyAgent/blob/main/docs/design/streaming.md)。
