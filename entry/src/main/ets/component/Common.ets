import { Palette } from '../common/Theme';

/** 区块标题 */
@Component
export struct SectionTitle {
  @Prop title: string = '';
  @Prop action: string = '';
  @Prop mainColor: string = '#131A26';
  @Prop subColor: string = '#5C6A80';
  onAction: () => void = () => {
  };

  build() {
    Row() {
      Text(this.title)
        .fontSize(16)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.mainColor)
      Blank()
      if (this.action.length > 0) {
        Text(this.action)
          .fontSize(13)
          .fontColor(this.subColor)
          .onClick(() => {
            this.onAction();
          })
      }
    }
    .width('100%')
    .padding({ left: 2, right: 2 })
  }
}

/** 空状态 */
@Component
export struct EmptyBox {
  @Prop icon: string = '🌿';
  @Prop text: string = '这里还没有内容';
  @Prop subColor: string = '#93A0B4';

  build() {
    Column({ space: 10 }) {
      Text(this.icon).fontSize(34)
      Text(this.text).fontSize(13).fontColor(this.subColor)
    }
    .width('100%')
    .padding({ top: 36, bottom: 36 })
    .justifyContent(FlexAlign.Center)
  }
}

/** 小标签 */
@Component
export struct TagPill {
  @Prop text: string = '';
  @Prop bg: string = '#E6EDFF';
  @Prop fg: string = '#3B6EF6';
  @Prop textSize: number = 11;

  build() {
    Text(this.text)
      .fontSize(this.textSize)
      .fontColor(this.fg)
      .backgroundColor(this.bg)
      .borderRadius(7)
      .padding({ left: 8, right: 8, top: 3, bottom: 3 })
  }
}

/** 卡片容器通用样式辅助 */
export function cardShadow(p: Palette): ShadowOptions {
  const opt: ShadowOptions = {
    radius: 18,
    color: p.isDark ? '#33000000' : '#0F1B2D4D',
    offsetX: 0,
    offsetY: 6
  };
  return opt;
}
