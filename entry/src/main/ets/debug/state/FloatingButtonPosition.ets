@ObservedV2
export class FloatingButtonPosition {
  @Trace x: number = 0;
  @Trace y: number = 0;
  @Trace buttonWidth: number = 56;
  @Trace buttonHeight: number = 40;
  private width: number = 0;
  private height: number = 0;
  private initialized: boolean = false;
  private startX: number = 0;
  private startY: number = 0;
  private dragged: boolean = false;

  resize(width: number, height: number): void {
    this.width = Math.max(0, width);
    this.height = Math.max(0, height);
    this.buttonWidth = Math.min(56, this.width);
    this.buttonHeight = Math.min(40, this.height);
    if (!this.initialized && this.width > 0 && this.height > 0) {
      this.x = this.width - this.buttonWidth - 16;
      this.y = this.height - this.buttonHeight - 8;
      this.initialized = true;
    }
    this.clamp();
  }

  beginPointer(): void {
    this.dragged = false;
  }

  beginDrag(): void {
    this.startX = this.x;
    this.startY = this.y;
    this.dragged = true;
  }

  move(offsetX: number, offsetY: number): void {
    this.x = this.startX + offsetX;
    this.y = this.startY + offsetY;
    this.clamp();
  }

  endDrag(): void {
    // 保留抑制标记，阻止同一次手势结束时的 click；下一次按下再解除。
    this.clamp();
  }

  canActivate(): boolean {
    return !this.dragged;
  }

  private clamp(): void {
    const horizontalMargin = this.width >= this.buttonWidth + 16 ? 8 : 0;
    const verticalMargin = this.height >= this.buttonHeight + 16 ? 8 : 0;
    this.x = Math.max(horizontalMargin,
      Math.min(this.x, this.width - this.buttonWidth - horizontalMargin));
    this.y = Math.max(verticalMargin,
      Math.min(this.y, this.height - this.buttonHeight - verticalMargin));
  }
}
