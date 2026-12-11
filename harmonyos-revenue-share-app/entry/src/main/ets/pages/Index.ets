import { common, Want } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { ACCESS_DATE, MEDIA_NOTES, POLICY_ITEMS, SETTLEMENT_NOTES, NoteItem, PolicyItem } from '../data/policy';

@Entry
@Component
struct Index {
  private openOfficial(url: string): void {
    const context = getContext(this) as common.UIAbilityContext;
    const want: Want = {
      action: 'ohos.want.action.viewData',
      uri: url
    };
    context.startAbility(want).catch((err: BusinessError) => {
      console.error(`Failed to open official link: ${JSON.stringify(err)}`);
    });
  }

  private kindColor(kind: string): string {
    if (kind === '官方') {
      return '#0A59F7';
    }
    if (kind === '官方激励') {
      return '#0E8A5F';
    }
    return '#8A6D1D';
  }

  @Builder
  KpiCard(value: string, label: string, hint: string) {
    Column({ space: 4 }) {
      Text(value)
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .fontColor('#0A59F7')
      Text(label)
        .fontSize(12)
        .fontWeight(FontWeight.Medium)
        .fontColor('#0B1220')
      Text(hint)
        .fontSize(10)
        .fontColor('#7A8496')
    }
    .alignItems(HorizontalAlign.Start)
    .layoutWeight(1)
    .padding(12)
    .backgroundColor(Color.White)
    .borderRadius(12)
  }

  @Builder
  SectionTitle(title: string) {
    Row({ space: 8 }) {
      Row()
        .width(4)
        .height(16)
        .backgroundColor('#0A59F7')
        .borderRadius(2)
      Text(title)
        .fontSize(16)
        .fontWeight(FontWeight.Bold)
        .fontColor('#0B1220')
    }
    .width('100%')
    .margin({ top: 20, bottom: 8 })
  }

  @Builder
  NoteRow(item: NoteItem) {
    Column({ space: 4 }) {
      Text(item.title)
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .fontColor('#0B1220')
      Text(item.detail)
        .fontSize(12)
        .fontColor('#5B6577')
        .lineHeight(18)
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
    .padding({ top: 8, bottom: 8 })
  }

  build() {
    Scroll() {
      Column() {
        Column({ space: 8 }) {
          Text($r('app.string.page_kicker'))
            .fontSize(11)
            .fontColor('#9CC3FF')
            .letterSpacing(1.5)
          Text($r('app.string.page_title'))
            .fontSize(28)
            .fontWeight(FontWeight.Bold)
            .fontColor(Color.White)
          Text($r('app.string.page_subtitle'))
            .fontSize(13)
            .fontColor('#C9D8F2')
          Row({ space: 6 }) {
            Text($r('app.string.page_access_date'))
              .fontSize(11)
              .fontColor('#C9D8F2')
            Text(ACCESS_DATE)
              .fontSize(11)
              .fontWeight(FontWeight.Medium)
              .fontColor(Color.White)
          }
          .padding({ left: 10, right: 10, top: 4, bottom: 4 })
          .backgroundColor('#1E3766')
          .borderRadius(999)
          .margin({ top: 4 })
        }
        .alignItems(HorizontalAlign.Start)
        .width('100%')
        .padding({ left: 20, right: 20, top: 28, bottom: 24 })
        .linearGradient({
          angle: 135,
          colors: [['#0A1B3D', 0.0], ['#0A59F7', 1.0]]
        })
        .borderRadius({ bottomLeft: 24, bottomRight: 24 })

        Row({ space: 8 }) {
          this.KpiCard('50:50', '游戏内购', '中国大陆')
          this.KpiCard('30:70', '非游戏', '华为 : 开发者')
          this.KpiCard('15%', '海外订阅抽成', '非游戏 · 开发者 85%')
        }
        .width('100%')
        .padding({ left: 16, right: 16 })
        .margin({ top: 12 })

        Column() {
          this.SectionTitle('标准分成（华为 : 开发者）')
          Text('比例为「华为 : 开发者」；点击每条可打开官方原文。')
            .fontSize(12)
            .fontColor('#7A8496')
            .width('100%')
            .margin({ bottom: 8 })

          Row() {
            Text('项目')
              .fontSize(10)
              .fontColor('#8A94A6')
              .layoutWeight(1.2)
            Text('比例')
              .fontSize(10)
              .fontColor('#8A94A6')
              .layoutWeight(0.9)
            Text('条件 / 来源')
              .fontSize(10)
              .fontColor('#8A94A6')
              .layoutWeight(1.9)
          }
          .width('100%')
          .padding({ left: 14, right: 14, bottom: 6 })

          ForEach(POLICY_ITEMS, (item: PolicyItem) => {
            Column({ space: 6 }) {
              Row({ space: 8 }) {
                Text(item.category)
                  .fontSize(10)
                  .fontColor('#0A59F7')
                  .padding({ left: 8, right: 8, top: 2, bottom: 2 })
                  .backgroundColor('#E8F0FE')
                  .borderRadius(999)
                Text(item.kind)
                  .fontSize(10)
                  .fontColor(this.kindColor(item.kind))
                  .padding({ left: 8, right: 8, top: 2, bottom: 2 })
                  .backgroundColor('#F1F4F9')
                  .borderRadius(999)
                Blank()
              }
              .width('100%')

              Text(item.title)
                .fontSize(15)
                .fontWeight(FontWeight.Medium)
                .fontColor('#0B1220')
                .width('100%')
              Text(item.ratio)
                .fontSize(18)
                .fontWeight(FontWeight.Bold)
                .fontColor('#0A59F7')
                .width('100%')
              Text(item.condition)
                .fontSize(12)
                .fontColor('#5B6577')
                .lineHeight(18)
                .width('100%')

              Row({ space: 8 }) {
                Text(item.source)
                  .fontSize(10)
                  .fontColor('#8A94A6')
                  .layoutWeight(1)
                  .maxLines(2)
                Button($r('app.string.page_official_link'))
                  .fontSize(11)
                  .fontColor('#0A59F7')
                  .backgroundColor('#E8F0FE')
                  .height(30)
                  .padding({ left: 12, right: 12 })
                  .onClick(() => this.openOfficial(item.url))
              }
              .width('100%')
              .margin({ top: 2 })
            }
            .alignItems(HorizontalAlign.Start)
            .width('100%')
            .padding(14)
            .backgroundColor(Color.White)
            .borderRadius(14)
            .margin({ bottom: 8 })
          }, (item: PolicyItem) => item.id)

          this.SectionTitle('结算条件')
          Column() {
            ForEach(SETTLEMENT_NOTES, (item: NoteItem) => {
              this.NoteRow(item)
              Divider().color('#EEF1F6')
            }, (item: NoteItem) => item.id)
          }
          .width('100%')
          .padding({ left: 14, right: 14 })
          .backgroundColor(Color.White)
          .borderRadius(14)

          this.SectionTitle('媒体口径（未获官方协议确认）')
          Column() {
            ForEach(MEDIA_NOTES, (item: NoteItem) => {
              this.NoteRow(item)
            }, (item: NoteItem) => item.id)
          }
          .width('100%')
          .padding(14)
          .backgroundColor('#FFF9EC')
          .borderRadius(14)
          .border({ width: 1, color: '#F3E2B8' })

          Column({ space: 6 }) {
            Text($r('app.string.page_disclaimer'))
              .fontSize(12)
              .fontColor('#5B6577')
              .lineHeight(18)
            Text($r('app.string.page_source_only'))
              .fontSize(11)
              .fontColor('#A35A00')
              .lineHeight(16)
            Text($r('app.string.page_source_note'))
              .fontSize(10)
              .fontColor('#8A94A6')
              .lineHeight(15)
          }
          .alignItems(HorizontalAlign.Start)
          .width('100%')
          .padding(14)
          .backgroundColor(Color.White)
          .borderRadius(14)
          .margin({ top: 12 })
        }
        .width('100%')
        .padding({ left: 16, right: 16, bottom: 24 })

        Text('官方来源：developer.huawei.com · 非华为官方应用')
          .fontSize(10)
          .fontColor('#9AA3B2')
          .margin({ bottom: 20 })
      }
      .width('100%')
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F3F6FB')
    .scrollBar(BarState.Auto)
  }
}
