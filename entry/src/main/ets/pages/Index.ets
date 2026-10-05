import { chatConfiguration } from '../chat/bootstrap/ChatConfig';
import { Citation } from '../chat/contracts/ChatMessage';
import { SourceSheet } from '../chat/sources/SourceSheet';
import { KeyboardAvoidMode } from '@kit.ArkUI';
import { getChatViewModel, attachChatPage, detachChatPage } from '../chat/bootstrap/ChatDependencies';
import { ChatViewModel } from '../chat/state/ChatViewModel';
import { ChatState } from '../chat/state/ChatState';
import { MessageList } from '../chat/components/MessageList';
import { Composer } from '../chat/components/Composer';
import { RequestStatus } from '../chat/components/RequestStatus';

@Entry
@ComponentV2
struct Index {
  private viewModel: ChatViewModel = getChatViewModel();
  @Local chat: ChatState = this.viewModel.state;
  @Local sourcesVisible: boolean = false;
  @Local selectedSources: Citation[] = [];

  @Builder
  sourcesContent() {
    SourceSheet({ citations: this.selectedSources })
  }

  aboutToAppear(): void {
    this.getUIContext().setKeyboardAvoidMode(KeyboardAvoidMode.RESIZE);
    attachChatPage();
  }

  aboutToDisappear(): void {
    detachChatPage();
  }

  build() {
    Column() {
      Row() {
        Column({ space: 3 }) {
          Text($r('app.string.chat_title')).fontSize(23).fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.chat_text'))
          Text($r('app.string.chat_subtitle')).fontSize(12)
            .fontColor($r('app.color.chat_secondary'))
        }.alignItems(HorizontalAlign.Start)
        Blank()
        Text(chatConfiguration.mode === 'fake' ? '模拟预览' : '在线服务').fontSize(11)
          .fontColor($r('app.color.chat_accent'))
          .padding({ left: 10, right: 10, top: 6, bottom: 6 })
          .backgroundColor($r('app.color.chat_bubble')).borderRadius(12)
      }.padding({ left: 22, right: 22, top: 16, bottom: 16 }).width('100%')
      Divider().color($r('app.color.chat_border'))
      Column() {
        MessageList({
          messages: this.chat.messages, pending: this.chat.pending,
          taskId: this.chat.task?.taskId ?? '',
          previews: this.chat.replyPreviews, previewsFrozen: this.chat.previewsFrozen,
          messagePreviewIds: this.chat.messagePreviewIds,
          hasOlder: this.chat.olderCursor !== null, loadingOlder: this.chat.loadingOlder,
          onLoadOlder: () => { this.viewModel.loadOlder(); },
          onSources: (citations: Citation[]) => {
            this.selectedSources = citations;
            this.sourcesVisible = true;
          },
          onLinkError: (message: string) => { this.chat.notice = message; }
        })
      }.layoutWeight(1).width('100%')
      RequestStatus({
        unconfirmed: this.chat.hasUnconfirmed, phase: this.chat.phase, notice: this.chat.notice,
        canRetryLoad: this.chat.canRetryLoad, canRetry: this.chat.canRetry,
        onRetry: () => { this.viewModel.requestRetry(); }
      })
      Composer({
        stopping: this.chat.phase === 'stopping', draft: this.chat.draft, canSend: this.chat.canSend, canStop: this.chat.canStop,
        onDraftChange: (text: string) => this.viewModel.setDraft(text),
        onSend: () => this.viewModel.requestSend(),
        onStop: () => this.viewModel.requestStop()
      })
    }
    .width('100%').height('100%')
    .backgroundColor($r('app.color.chat_background'))
    .bindSheet($$this.sourcesVisible, this.sourcesContent(), { height: '70%', showClose: true })
  }
}
