import { CodeBlock } from './CodeBlock';
import { InlinePart, MarkdownBlock, parseMarkdown } from './MarkdownParser';
import { openSourceLink } from '../sources/SourceLink';
import { common } from '@kit.AbilityKit';
import { ReplyPresentationState } from '../preview/ReplyPresentationState';

// Reused block/part positions track field updates instead of retaining old plain objects.
@ObservedV2
class InlineDisplayPart implements InlinePart {
  @Trace text: string = '';
  @Trace kind: 'plain' | 'bold' | 'italic' | 'code' | 'link' = 'plain';
  @Trace url: string = '';

  update(part: InlinePart): void {
    this.text = part.text;
    this.kind = part.kind;
    this.url = part.url;
  }
}

@ObservedV2
class MarkdownDisplayBlock {
  @Trace kind: 'paragraph' | 'heading' | 'list' | 'code' = 'paragraph';
  @Trace text: string = '';
  @Trace level: number = 0;
  @Trace language: string = '';
  @Trace parts: InlineDisplayPart[] = [];

  update(block: MarkdownBlock): void {
    this.kind = block.kind;
    this.text = block.text;
    this.level = block.level;
    this.language = block.language;
    this.parts = block.parts.map((part: InlinePart, index: number): InlineDisplayPart => {
      const item = this.parts[index] ?? new InlineDisplayPart();
      item.update(part);
      return item;
    });
  }
}

@ComponentV2
export struct MarkdownContent {
  @Param content: string = '';
  @Param contentId: string = '';
  @Param presentation: ReplyPresentationState = new ReplyPresentationState();
  @Local blocks: MarkdownDisplayBlock[] = [];
  @Event onLinkError: (message: string) => void = () => {};

  aboutToAppear(): void {
    this.updateBlocks();
  }

  @Monitor('content', 'contentId')
  onContentChanged(): void {
    this.updateBlocks();
  }

  private updateBlocks(): void {
    // The list supplies already coalesced display text; formal messages never share that timer.
    this.blocks = parseMarkdown(this.content).map((block: MarkdownBlock, index: number): MarkdownDisplayBlock => {
      const item = this.blocks[index] ?? new MarkdownDisplayBlock();
      item.update(block);
      return item;
    });
    const codeIds: string[] = [];
    this.blocks.forEach((block: MarkdownDisplayBlock, index: number) => {
      if (block.kind === 'code') {
        codeIds.push(index.toString());
      }
    });
    this.presentation.retainCodeBlocks(this.contentId, codeIds);
  }

  private openLink(url: string): void {
    if (url !== '') {
      openSourceLink(url, this.getUIContext().getHostContext() as common.UIAbilityContext,
        this.onLinkError);
    }
  }

  build() {
    Column({ space: 12 }) {
      Repeat(this.blocks)
        .each((block: RepeatItem<MarkdownDisplayBlock>) => {
          if (block.item.kind === 'code') {
            CodeBlock({ code: block.item.text, language: block.item.language,
              blockId: this.contentId + ':' + block.index.toString(),
              expanded: this.presentation.isExpanded(this.contentId, block.index.toString()),
              onExpandedChange: (expanded: boolean) => {
                this.presentation.setExpanded(this.contentId, block.index.toString(), expanded);
              } })
          } else {
            Text() {
              Repeat(block.item.parts)
                .each((part: RepeatItem<InlineDisplayPart>) => {
                  Span(part.item.text)
                    .fontWeight(part.item.kind === 'bold' || block.item.kind === 'heading' ? FontWeight.Medium : FontWeight.Normal)
                    .fontStyle(part.item.kind === 'italic' ? FontStyle.Italic : FontStyle.Normal)
                    .fontFamily(part.item.kind === 'code' ? 'monospace' : 'HarmonyOS Sans')
                    .fontColor(part.item.kind === 'link' ? $r('app.color.chat_accent') : $r('app.color.chat_text'))
                    .decoration({ type: part.item.kind === 'link' ? TextDecorationType.Underline : TextDecorationType.None })
                    .onClick(() => this.openLink(part.item.url))
                })
                .key((_part: InlineDisplayPart, index: number) => index.toString())
            }.fontSize(block.item.kind === 'heading' ? 22 - Math.min(block.item.level, 4) : 16)
              .lineHeight(27).width('100%').copyOption(CopyOptions.LocalDevice)
          }
        })
        .key((_block: MarkdownDisplayBlock, index: number) => index.toString())
    }.alignItems(HorizontalAlign.Start).width('100%')
  }
}
