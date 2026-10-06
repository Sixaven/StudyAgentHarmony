import { FloatingButtonPosition } from '../state/FloatingButtonPosition';
@ComponentV2
export struct DebugButton {
  @Require @Param location: FloatingButtonPosition;
  @Event onOpen: () => void = () => {};
  build() {
    Button('调试').id('debug-button').accessibilityText('调试').fontSize(12)
      .width(this.location.buttonWidth).height(this.location.buttonHeight)
      .position({ x: this.location.x, y: this.location.y })
      .onTouch((event: TouchEvent) => {
        if (event.type === TouchType.Down) {
          this.location.beginPointer();
        }
      })
      .onKeyEvent(() => { this.location.beginPointer(); })
      .onClick(() => {
        if (this.location.canActivate()) {
          this.onOpen();
        }
      })
      .priorityGesture(
        PanGesture({ fingers: 1, direction: PanDirection.All, distance: 8 })
          .onActionStart((event: GestureEvent) => {
            this.location.beginDrag();
            this.location.move(event.offsetX, event.offsetY);
          })
          .onActionUpdate((event: GestureEvent) => {
            this.location.move(event.offsetX, event.offsetY);
          })
          .onActionEnd(() => { this.location.endDrag(); })
          .onActionCancel(() => { this.location.endDrag(); })
      )
  }
}
