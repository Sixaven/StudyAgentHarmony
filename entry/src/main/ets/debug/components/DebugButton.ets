@ComponentV2
export struct DebugButton {
  @Event onOpen: () => void = () => {};
  build() {
    Button('调试').id('debug-button').accessibilityText('调试').fontSize(12)
      .onClick(() => this.onOpen())
  }
}
