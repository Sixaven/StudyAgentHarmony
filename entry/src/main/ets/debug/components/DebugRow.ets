import { DebugFeature } from '../contracts/DebugFeature';
@ComponentV2
export struct DebugRow {
  @Param feature: DebugFeature = { id: 'environment', title: '环境与连接', control: 'detail' };
  @Param summary: string = '尚未读取';
  @Param actionLabel: string = '清除';
  @Param available: boolean = true;
  @Event onSelect: () => void = () => {};
  build() {
    Button() {
      Row() {
        Column({ space: 5 }) {
          Text(this.feature.title).fontSize(16)
            .fontColor(this.feature.control === 'action' ? '#BC3838' : '#1F2937')
          Text(this.summary).fontSize(12).fontColor('#657084')
        }.alignItems(HorizontalAlign.Start)
        Blank()
        Text(this.feature.control === 'detail' ? '›' : this.actionLabel).fontSize(20)
      }.padding(16).width('100%')
    }.id('debug-entry-' + this.feature.id).type(ButtonType.Normal).backgroundColor('#FFFFFF').enabled(this.available)
      .onClick(() => this.onSelect())
  }
}
