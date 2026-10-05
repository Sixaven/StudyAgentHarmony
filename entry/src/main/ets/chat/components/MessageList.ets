import { ChatMessage, Citation, PendingMessage } from '../contracts/ChatMessage';
import { ReplyPreview } from '../contracts/ChatTask';
import { MarkdownBlock, parseMarkdown } from '../content/MarkdownParser';
import { PreviewDisplay, PreviewRefresh } from '../preview/PreviewRefresh';
import { formalReplyKey, previewReplyKey, ReplyPresentationState } from '../preview/ReplyPresentationState';
import { PreviewDisplayItem, ReplyPreviewItem } from '../preview/ReplyPreviewItem';
import { MessageItem } from './MessageItem';
import { FrameCallback } from '@kit.ArkUI';

interface ReadingAnchor {
  id: string;
  top: number;
}

class ReadingFrame extends FrameCallback {
  private restore: () => void;

  constructor(restore: () => void) {
    super();
    this.restore = restore;
  }

  onIdle(_timeLeftInNano: number): void {
    this.restore();
  }
}

@ComponentV2
export struct MessageList {
  @Param @Require messages: ChatMessage[];
  @Param @Require pending: PendingMessage[];
  @Param taskId: string = '';
  @Param previews: ReplyPreview[] = [];
  @Param previewsFrozen: boolean = false;
  @Param messagePreviewIds: Map<string, string> = new Map();
  @Local presentation: ReplyPresentationState = new ReplyPresentationState();
  @Local displayedPreviews: PreviewDisplayItem[] = [];
  @Local displayedTaskId: string = '';
  @Local displayedFrozen: boolean = false;
  @Event onSources: (citations: Citation[]) => void = () => {};
  @Event onLinkError: (message: string) => void = () => {};
  @Param hasOlder: boolean = false;
  @Param loadingOlder: boolean = false;
  @Event onLoadOlder: () => void = () => {};
  @Local following: boolean = true;
  private scroller: Scroller = new Scroller();
  private refresh: PreviewRefresh | null = null;
  private followTimer: number = -1;
  private userScrollFrame: boolean = false;
  private formalContents: Map<string, string> = new Map();
  private pendingKey: string = '';
  private previewItems: Map<string, PreviewDisplayItem> = new Map();
  private previousMessageIds: string[] = [];
  private readingGeneration: number = 0;

  aboutToAppear(): void {
    this.refresh = new PreviewRefresh((display: PreviewDisplay) => {
      this.displayedTaskId = display.taskId;
      const nextItems: Map<string, PreviewDisplayItem> = new Map();
      this.displayedPreviews = display.previews.map((preview: ReplyPreview): PreviewDisplayItem => {
        const key = previewReplyKey(display.taskId, preview.draftId);
        let item = this.previewItems.get(key);
        if (item === undefined) {
          item = new PreviewDisplayItem(preview);
        } else {
          item.update(preview);
        }
        nextItems.set(key, item);
        return item;
      });
      this.previewItems = nextItems;
      this.displayedFrozen = display.frozen;
      this.scheduleFollow();
    });
    this.updatePresentation();
  }

  aboutToDisappear(): void {
    this.refresh?.dispose();
    this.refresh = null;
    if (this.followTimer !== -1) {
      clearTimeout(this.followTimer);
      this.followTimer = -1;
    }
    this.presentation.clear();
    this.formalContents.clear();
    this.pendingKey = '';
    this.previewItems.clear();
    this.previousMessageIds = [];
    this.readingGeneration++;
  }

  @Monitor('messages', 'pending', 'previews', 'taskId', 'messagePreviewIds', 'previewsFrozen')
  onMessagesChanged(): void {
    this.updatePresentation();
  }

  private updatePresentation(): void {
    const messageIds = this.messages.map((message: ChatMessage) => message.messageId);
    const previousFirst = this.previousMessageIds[0];
    if (!this.following && previousFirst !== undefined && messageIds.indexOf(previousFirst) > 0) {
      this.preservePrependPosition();
    }
    this.previousMessageIds = messageIds;
    let formalChanged = false;
    // Only the explicit current-task association moves expansion into a formal identity.
    this.messagePreviewIds.forEach((draftId: string, messageId: string) => {
      if (this.presentation.transfer(this.taskId, draftId, messageId)) {
        this.formalContents.delete(messageId);
      }
    });
    this.presentation.retainPreviews(this.taskId,
      this.previews.map((preview: ReplyPreview) => preview.draftId));
    this.messages.forEach((message: ChatMessage) => {
      const contentKey = message.format + ':' + message.content;
      if (this.formalContents.get(message.messageId) === contentKey) {
        return;
      }
      this.formalContents.set(message.messageId, contentKey);
      formalChanged = true;
      const codeIds: string[] = [];
      if (message.format === 'markdown') {
        parseMarkdown(message.content).forEach((block: MarkdownBlock, index: number) => {
          if (block.kind === 'code') {
            codeIds.push(index.toString());
          }
        });
      }
      this.presentation.retainCodeBlocks(formalReplyKey(message.messageId), codeIds);
    });
    this.refresh?.update(this.taskId, this.previews, this.previewsFrozen,
      messageIds, this.messagePreviewIds);
    const pendingKey = JSON.stringify(this.pending.map((item: PendingMessage) => item.requestId));
    if (formalChanged || pendingKey !== this.pendingKey) {
      this.pendingKey = pendingKey;
      this.scheduleFollow();
    }
  }

  private captureReadingAnchor(): ReadingAnchor | null {
    try {
      const components = this.getUIContext().getComponentUtils();
      const viewport = components.getRectangleById('chat-message-list');
      const top = viewport.windowOffset.y;
      const bottom = top + viewport.size.height;
      for (const messageId of this.previousMessageIds) {
        const id = 'chat-message-' + messageId;
        const item = components.getRectangleById(id);
        if (item.size.height > 0 && item.windowOffset.y + item.size.height > top &&
          item.windowOffset.y < bottom) {
          return { id: id, top: item.windowOffset.y };
        }
      }
    } catch (_) {
      // A disappearing UI context has no reading position to restore.
      return null;
    }
    return null;
  }

  private preservePrependPosition(): void {
    const anchor = this.captureReadingAnchor();
    if (anchor === null) {
      return;
    }
    const generation = ++this.readingGeneration;
    // The fixed history header can remain the native first item; preserve the actual message.
    this.getUIContext().postFrameCallback(new ReadingFrame(() => {
      if (generation !== this.readingGeneration || this.following || this.refresh === null) {
        return;
      }
      try {
        const current = this.getUIContext().getComponentUtils().getRectangleById(anchor.id);
        const displacement = current.windowOffset.y - anchor.top;
        if (current.size.height > 0 && Math.abs(displacement) > 0.5) {
          this.scroller.scrollBy(0, this.getUIContext().px2vp(displacement));
        }
      } catch (_) {
        return;
      }
    }));
  }

  private scheduleFollow(): void {
    if (!this.following || this.followTimer !== -1) {
      return;
    }
    this.followTimer = setTimeout(() => {
      this.followTimer = -1;
      if (this.following && this.refresh !== null) {
        this.scroller.scrollEdge(Edge.Bottom);
      }
    }, 0);
  }

  private isUserScroll(source: ScrollSource): boolean {
    return source === ScrollSource.DRAG || source === ScrollSource.FLING ||
      source === ScrollSource.OTHER_USER_INPUT || source === ScrollSource.SCROLL_BAR ||
      source === ScrollSource.SCROLL_BAR_FLING;
  }

  private pendingMessage(item: PendingMessage): ChatMessage {
    return {
      messageId: 'pending-' + item.requestId, chatId: '', sequence: 0, role: 'user',
      format: 'plain', content: item.text, createdAt: '', requestId: item.requestId,
      taskId: null, origin: 'interactive', draftId: null, citations: []
    };
  }

  build() {
    Stack({ alignContent: Alignment.BottomEnd }) {
      List({ space: 26, scroller: this.scroller }) {
        if (this.messages.length > 0) {
          ListItem() {
            Button(this.hasOlder ? $r('app.string.chat_older') : '已显示全部消息')
              .type(ButtonType.Normal).backgroundColor(Color.Transparent)
              .fontColor($r('app.color.chat_secondary')).fontSize(13)
              .width('100%').height(44)
              .enabled(this.hasOlder && !this.loadingOlder)
              .onClick(() => this.onLoadOlder())
          }
        }
        if (this.messages.length === 0 && this.pending.length === 0 && this.displayedPreviews.length === 0) {
          ListItem() {
            Text($r('app.string.chat_empty')).fontSize(16).lineHeight(26)
              .fontColor($r('app.color.chat_secondary')).padding({ top: 32 })
          }
        }
        ForEach(this.messages, (message: ChatMessage) => {
          ListItem() {
            MessageItem({ message: message, onSources: this.onSources, onLinkError: this.onLinkError,
              presentation: this.presentation })
          }.onAreaChange(() => this.scheduleFollow())
        }, (message: ChatMessage) => message.messageId)
        Repeat(this.displayedPreviews)
          .each((item: RepeatItem<PreviewDisplayItem>) => {
            ListItem() {
              ReplyPreviewItem({ preview: item.item, taskId: this.displayedTaskId,
                presentation: this.presentation, frozen: this.displayedFrozen, onLinkError: this.onLinkError })
            }.onAreaChange(() => this.scheduleFollow())
          })
          .key((preview: PreviewDisplayItem) => previewReplyKey(this.displayedTaskId, preview.draftId))
        ForEach(this.pending, (item: PendingMessage) => {
          ListItem() {
            MessageItem({ message: this.pendingMessage(item), pending: true })
          }
        }, (item: PendingMessage) => 'pending-' + item.requestId)
      }
      .width('100%').height('100%')
      .id('chat-message-list')
      .padding({ left: 22, right: 22, top: 20, bottom: 20 })
      .maintainVisibleContentPosition(true)
      .onAreaChange(() => this.scheduleFollow())
      .onWillScroll((offset: number, _state: ScrollState, source: ScrollSource) => {
        this.userScrollFrame = offset !== 0 && this.isUserScroll(source);
        if (this.userScrollFrame && offset < 0) {
          this.following = false;
        }
      })
      .onDidScroll(() => {
        // Content growth, pagination and keyboard layout are not user scroll intent.
        if (this.userScrollFrame) {
          this.following = this.scroller.isAtEnd();
        }
        this.userScrollFrame = false;
      })
      if (!this.following) {
        Button($r('app.string.chat_latest'))
          .id('chat-latest')
          .fontSize(13).height(44).margin(16)
          .backgroundColor($r('app.color.chat_accent'))
          .fontColor($r('app.color.chat_on_accent'))
          .onClick(() => {
            this.following = true;
            this.scheduleFollow();
          })
      }
    }.width('100%').height('100%')
  }
}
