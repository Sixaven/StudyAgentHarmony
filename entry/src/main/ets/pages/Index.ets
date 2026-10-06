import { getResetController } from '../debug/bootstrap/DebugDependencies';
import { ResetController } from '../debug/features/reset/ResetController';
import { FloatingButtonPosition } from '../debug/state/FloatingButtonPosition';
import { ResetConfirm } from '../debug/features/reset/ResetConfirm';
import { ResetState } from '../debug/features/reset/ResetState';
import { getDebugViewModel } from '../debug/bootstrap/DebugDependencies';
import { debugConfiguration } from '../debug/bootstrap/DebugConfig';
import { DebugViewModel } from '../debug/state/DebugViewModel';
import { DebugState } from '../debug/state/DebugState';
import { DebugButton } from '../debug/components/DebugButton';
import { DebugSheet } from '../debug/components/DebugSheet';
import { DebugDetailHost } from '../debug/components/DebugDetailHost';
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
  private debugModel: DebugViewModel = getDebugViewModel();
  private resetController: ResetController = getResetController();
  @Local reset: ResetState = this.resetController.state;
  @Local debug: DebugState = this.debugModel.state;
  @Local debugPosition: FloatingButtonPosition = new FloatingButtonPosition();
  @Local sourcesVisible: boolean = false;
  @Local selectedSources: Citation[] = [];

  @Builder
  sourcesContent() {
    SourceSheet({ citations: this.selectedSources })
  }

  @Builder
  debugContent() {
    DebugSheet({ model: this.debugModel, state: this.debug })
  }

  @Builder
  resetConfirmation() {
    ResetConfirm({ model: this.resetController, state: this.reset,
      allowed: this.debugModel.canReset(this.chat.chatId, this.chat.resetBarrier,
        this.reset.hasIntent, this.reset.busy) })
  }

  onBackPress(): boolean {
    if (this.reset.confirmationVisible) {
      this.resetController.cancelConfirmation();
      return true;
    }
    if (this.debug.detail !== null) {
      this.debugModel.back();
      return true;
    }
    if (this.debug.sheetVisible) {
      this.debugModel.close();
      return true;
    }
    return false;
  }

  aboutToAppear(): void {
    this.debugModel.setSourceCloser(() => {
      this.sourcesVisible = false;
    });
    this.getUIContext().setKeyboardAvoidMode(KeyboardAvoidMode.RESIZE);
    this.debugModel.setResetCleaner(() => {
      this.sourcesVisible = false;
      this.selectedSources = [];
    });
    attachChatPage();
  }

  aboutToDisappear(): void {
    this.debugModel.close();
    detachChatPage();
  }

  build() {
    Stack({ alignContent: Alignment.BottomEnd }) {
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
        Stack({ alignContent: Alignment.TopStart }) {
          MessageList({
            messages: this.chat.messages, pending: this.chat.pending,
            taskId: this.chat.task?.taskId ?? '',
            previews: this.chat.replyPreviews, previewsFrozen: this.chat.previewsFrozen,
            messagePreviewIds: this.chat.messagePreviewIds,
            hasOlder: this.chat.olderCursor !== null, loadingOlder: this.chat.loadingOlder,
            onLoadOlder: () => { this.viewModel.loadOlder(); },
            onSources: (citations: Citation[]) => {
              this.debugModel.close();
              this.selectedSources = citations;
              this.sourcesVisible = true;
            },
            onLinkError: (message: string) => { this.chat.notice = message; }
          })
          if (debugConfiguration.enabled && !this.debug.sheetVisible && this.debug.detail === null) {
            DebugButton({ location: this.debugPosition, onOpen: () => {
              this.getUIContext().getFocusController().clearFocus();
              this.debugModel.openList();
            } })
          }
        }.layoutWeight(1).width('100%')
          .onAreaChange((_previous: Area, current: Area) => {
            this.debugPosition.resize(Number(current.width), Number(current.height));
          })
        RequestStatus({
          unconfirmed: this.chat.hasUnconfirmed, phase: this.chat.phase, notice: this.chat.notice,
          canRetryLoad: this.chat.canRetryLoad, canRetry: this.chat.canRetry,
          onRetry: () => { this.viewModel.requestRetry(); }
        })
        if (this.reset.hasIntent) {
          Column({ space: 4 }) {
            Text('学习重置待核对，暂不能发送。' + this.reset.notice).fontSize(12).fontColor('#BC3838')
            Button(this.reset.phase === 'local_cleanup' ? '完成本地清理' : '重新核对重置')
              .id('debug-reset-reconcile').enabled(!this.reset.busy).onClick(() => this.resetController.reconcile())
          }.width('100%').padding(8)
        }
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

      if (this.debug.detail !== null) {
        DebugDetailHost({ model: this.debugModel, state: this.debug })
      }
    }.width('100%').height('100%')
    .bindContentCover($$this.reset.confirmationVisible, this.resetConfirmation(), {
      modalTransition: ModalTransition.NONE,
      backgroundColor: Color.Transparent,
      onWillDismiss: () => { this.resetController.cancelConfirmation(); }
    })
    .bindSheet($$this.debug.sheetVisible, this.debugContent(), { height: '50%', showClose: true,
      onDisappear: () => {
        if (this.debug.detail === null) {
          this.debugModel.invalidate();
        }
      } })
  }
}
