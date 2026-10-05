@ComponentV2
export struct CodeBlock {
  @Param code: string = '';
  @Param language: string = '';
  @Param blockId: string = '';
  @Param expanded: boolean = false;
  @Event onExpandedChange: (expanded: boolean) => void = () => {};

  private visibleCode(): string {
    if (this.expanded) {
      return this.code;
    }
    return this.code.split('\n').slice(0, 8).join('\n');
  }

  build() {
    Column({ space: 8 }) {
      Text(this.language || '代码').fontSize(12).fontColor($r('app.color.chat_secondary'))
      Scroll() {
        Text(this.visibleCode())
          .id('chat-code-' + this.blockId)
          .fontFamily('monospace').fontSize(14).lineHeight(23)
          .fontColor($r('app.color.chat_text')).copyOption(CopyOptions.LocalDevice)
          .padding({ bottom: 8 })
      }.scrollable(ScrollDirection.Horizontal).width('100%')
        .align(Alignment.TopStart).scrollBar(BarState.Auto)
      if (this.code.split('\n').length > 8) {
        Button(this.expanded ? '收起代码' : '展开代码')
          .id('chat-code-toggle-' + this.blockId)
          .height(44).fontSize(13).backgroundColor(Color.Transparent)
          .fontColor($r('app.color.chat_accent'))
          .onClick(() => {
            this.onExpandedChange(!this.expanded);
          })
      }
    }.alignItems(HorizontalAlign.Start).width('100%').padding(14)
      .backgroundColor($r('app.color.chat_bubble')).borderRadius(12)
  }
}
