import { ReplyPreview } from '../contracts/ChatTask';
import { MarkdownContent } from '../content/MarkdownContent';
import { previewReplyKey, ReplyPresentationState } from './ReplyPresentationState';

// Keep a stable observed identity so cumulative text updates reach reused V2 children.
@ObservedV2
export class PreviewDisplayItem implements ReplyPreview {
  @Trace draftId: string;
  @Trace order: number;
  @Trace text: string;
  @Trace revision: number;

  constructor(preview: ReplyPreview) {
    this.draftId = preview.draftId;
    this.order = preview.order;
    this.text = preview.text;
    this.revision = preview.revision;
  }

  update(preview: ReplyPreview): void {
    this.text = preview.text;
    this.revision = preview.revision;
  }
}

@ComponentV2
export struct ReplyPreviewItem {
  @Param @Require preview: PreviewDisplayItem;
  @Param @Require taskId: string;
  @Param @Require presentation: ReplyPresentationState;
  @Param frozen: boolean = false;
  @Event onLinkError: (message: string) => void = () => {};

  build() {
    Column({ space: 6 }) {
      Text($r('app.string.chat_assistant'))
        .fontSize(12).fontColor($r('app.color.chat_accent'))
      MarkdownContent({ content: this.preview.text,
        contentId: previewReplyKey(this.taskId, this.preview.draftId),
        presentation: this.presentation, onLinkError: this.onLinkError })
      Text(this.frozen ? $r('app.string.chat_preview_frozen') : $r('app.string.chat_generating'))
        .fontSize(12).fontColor($r('app.color.chat_secondary'))
    }.alignItems(HorizontalAlign.Start).width('100%').id('chat-preview-' + this.preview.draftId)
  }
}
