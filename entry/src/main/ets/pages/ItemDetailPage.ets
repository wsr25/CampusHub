import { router, promptAction } from '@kit.ArkUI';
import { CampusItem } from '../model/Models';
import { Palette, paletteOf, RADIUS_CARD, withAlpha, cardShadow } from '../common/Theme';
import { SectionTitle, TagPill, EmptyBox } from '../component/Common';
import { timeAgo } from '../common/DateUtil';
import { EditBus } from '../common/EditBus';
import { MarketApi, ItemResp, LikeResp, RemoteComment, RemoteItem } from '../service/MarketApi';

const DETAIL_POLL_MS: number = 3000;

@Entry
@Component
struct ItemDetailPage {
  @StorageProp('darkMode') darkMode: boolean = false;
  @StorageProp('accent') accent: string = 'blue';
  @StorageProp('marketUrl') marketUrl: string = '';
  @StorageProp('deviceId') deviceId: string = '';
  @StorageProp('userName') userName: string = '同学';
  @StorageProp('dataVersion') @Watch('onData') dataVersion: number = 0;

  @State item: CampusItem = new CampusItem();
  @State comments: RemoteComment[] = [];
  @State likes: number = 0;
  @State liked: boolean = false;
  @State input: string = '';
  @State sending: boolean = false;
  @State connected: boolean = false;
  @State nowTs: number = Date.now();
  @State loaded: boolean = false;

  private pollTimer: number = -1;
  private clockTimer: number = -1;
  private cacheKey: string = '';
  private cachePal: Palette = paletteOf(false, 'blue');

  private c(): Palette {
    const key: string = this.darkMode + '_' + this.accent;
    if (key !== this.cacheKey) {
      this.cacheKey = key;
      this.cachePal = paletteOf(this.darkMode, this.accent);
    }
    return this.cachePal;
  }

  aboutToAppear(): void {
    const src: CampusItem | undefined = EditBus.detailItem;
    if (src !== undefined) {
      this.item = src;
      this.likes = src.likes;
      this.liked = src.liked;
      this.connected = src.fromServer;
      this.loaded = true;
    }
    this.fetchDetail();
    this.pollTimer = setInterval(() => {
      this.fetchDetail();
    }, DETAIL_POLL_MS);
    this.clockTimer = setInterval(() => {
      this.nowTs = Date.now();
    }, 30000);
  }

  aboutToDisappear(): void {
    if (this.pollTimer >= 0) {
      clearInterval(this.pollTimer);
      this.pollTimer = -1;
    }
    if (this.clockTimer >= 0) {
      clearInterval(this.clockTimer);
      this.clockTimer = -1;
    }
  }

  onData(): void {
    this.fetchDetail();
  }

  private applyRemote(ri: RemoteItem): void {
    this.item = MarketApi.toCampus(ri);
    this.likes = this.item.likes;
    this.liked = this.item.liked;
    this.comments = ri.comments !== undefined && ri.comments !== null ? ri.comments : [];
    this.loaded = true;
  }

  private async fetchDetail(): Promise<void> {
    const base: string = MarketApi.normalizeBase(this.marketUrl);
    const id: string = this.item.remoteId;
    if (base.length === 0 || id.length === 0) {
      return;
    }
    try {
      const resp: ItemResp = await MarketApi.get(base, id, this.deviceId);
      this.applyRemote(resp.item);
      this.connected = true;
      this.nowTs = Date.now();
    } catch (err) {
      this.connected = false;
    }
  }

  private isMine(): boolean {
    return this.deviceId.length > 0 && this.item.authorId === this.deviceId;
  }

  private imageSrc(): string {
    if (this.item.imageUrl.length > 0) {
      return MarketApi.imageSrc(this.marketUrl, this.item.imageUrl);
    }
    if (this.item.imagePath.length > 0) {
      return 'file://' + this.item.imagePath;
    }
    return '';
  }

  private initial(name: string): string {
    return name.length > 0 ? name.substring(0, 1) : '同';
  }

  private catEmoji(): string {
    const c: string = this.item.category;
    if (c === '图书') {
      return '📚';
    }
    if (c === '数码') {
      return '🎧';
    }
    if (c === '电器') {
      return '🔌';
    }
    if (c === '证件') {
      return '🪪';
    }
    if (c === '交通') {
      return '🚲';
    }
    return '🧺';
  }

  private async toggleLike(): Promise<void> {
    const base: string = MarketApi.normalizeBase(this.marketUrl);
    if (!this.connected || base.length === 0) {
      promptAction.showToast({ message: '未连接集市服务器，暂时不能点赞' });
      return;
    }
    try {
      const r: LikeResp = await MarketApi.like(base, this.item.remoteId, this.deviceId);
      this.likes = r.likes;
      this.liked = r.liked;
    } catch (err) {
      promptAction.showToast({ message: '点赞失败，请检查网络' });
    }
  }

  private async sendComment(): Promise<void> {
    const text: string = this.input.trim();
    if (text.length === 0 || this.sending) {
      return;
    }
    const base: string = MarketApi.normalizeBase(this.marketUrl);
    if (!this.connected || base.length === 0) {
      promptAction.showToast({ message: '未连接集市服务器，暂时不能留言' });
      return;
    }
    this.sending = true;
    try {
      const resp: ItemResp = await MarketApi.comment(base, this.item.remoteId, this.userName, this.deviceId, text);
      this.applyRemote(resp.item);
      this.input = '';
      promptAction.showToast({ message: '留言已发送' });
    } catch (err) {
      promptAction.showToast({ message: '留言失败，请检查网络' });
    }
    this.sending = false;
  }

  private goEdit(): void {
    EditBus.item = this.item;
    EditBus.itemId = this.item.id;
    router.pushUrl({ url: 'pages/ItemEditPage' });
  }

  @Builder
  CommentRow(cm: RemoteComment) {
    Row({ space: 10 }) {
      Stack() {
        Text(this.initial(cm.author))
          .fontSize(11)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.c().primary)
      }
      .width(26)
      .height(26)
      .borderRadius(9)
      .backgroundColor(this.c().primarySoft)
      .alignContent(Alignment.Center)

      Column({ space: 3 }) {
        Row({ space: 6 }) {
          Text(cm.author)
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.c().text)
          if (cm.authorId === this.deviceId && this.deviceId.length > 0) {
            Text('我')
              .fontSize(9)
              .fontColor(this.c().primary)
              .backgroundColor(this.c().primarySoft)
              .borderRadius(5)
              .padding({ left: 5, right: 5, top: 1, bottom: 1 })
          }
          Blank()
          Text(timeAgo(cm.createdAt, this.nowTs))
            .fontSize(10)
            .fontColor(this.c().faint)
        }
        .width('100%')

        Text(cm.text)
          .fontSize(13)
          .fontColor(this.c().sub)
          .width('100%')
          .lineHeight(19)
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
    }
    .width('100%')
    .alignItems(VerticalAlign.Top)
    .padding({ top: 10, bottom: 10 })
  }

  build() {
    Column() {
      // 顶部栏
      Row() {
        Text('‹ 返回')
          .fontSize(14)
          .fontColor(this.c().sub)
          .onClick(() => {
            router.back();
          })
        Blank()
        Text('内容详情')
          .fontSize(16)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.c().text)
        Blank()
        if (this.isMine()) {
          Text('编辑')
            .fontSize(14)
            .fontColor(this.c().primary)
            .onClick(() => {
              this.goEdit();
            })
        } else {
          Text('编辑').fontSize(14).fontColor(Color.Transparent)
        }
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 12, bottom: 12 })

      Scroll() {
        Column({ space: 12 }) {
          // 图片
          if (this.imageSrc().length > 0) {
            Image(this.imageSrc())
              .width('100%')
              .height(220)
              .objectFit(ImageFit.Cover)
              .borderRadius(RADIUS_CARD)
          } else {
            Column() {
              Text(this.catEmoji()).fontSize(52)
            }
            .width('100%')
            .height(150)
            .justifyContent(FlexAlign.Center)
            .backgroundColor(this.c().card)
            .borderRadius(RADIUS_CARD)
          }

          // 主信息卡
          Column({ space: 12 }) {
            Row({ space: 8 }) {
              Text(this.item.title)
                .fontSize(19)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.c().text)
                .layoutWeight(1)
              if (this.item.kind === 0) {
                Text('¥' + this.item.price)
                  .fontSize(21)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.c().danger)
              } else {
                TagPill({
                  text: this.item.kind === 1 ? '寻物启事' : '招领启事',
                  bg: this.item.kind === 1 ? withAlpha(this.c().danger, 0.12) : withAlpha(this.c().success, 0.14),
                  fg: this.item.kind === 1 ? this.c().danger : this.c().success,
                  textSize: 11
                })
              }
            }
            .width('100%')
            .alignItems(VerticalAlign.Top)

            Row({ space: 6 }) {
              TagPill({ text: this.item.category, bg: this.c().cardAlt, fg: this.c().sub, textSize: 10 })
              if (this.item.status === 1) {
                TagPill({ text: '已完成', bg: this.c().cardAlt, fg: this.c().faint, textSize: 10 })
              } else {
                TagPill({ text: '进行中', bg: this.c().primarySoft, fg: this.c().primary, textSize: 10 })
              }
              if (this.isMine()) {
                TagPill({ text: '我的发布', bg: this.c().primarySoft, fg: this.c().primary, textSize: 10 })
              }
              Blank()
              Text('发布于 ' + timeAgo(this.item.createdAt, this.nowTs))
                .fontSize(10)
                .fontColor(this.c().faint)
            }
            .width('100%')

            Divider().color(this.c().line).strokeWidth(0.5)

            // 发布者
            Row({ space: 10 }) {
              Stack() {
                Text(this.initial(this.item.author))
                  .fontSize(16)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.c().onPrimary)
              }
              .width(40)
              .height(40)
              .borderRadius(13)
              .linearGradient({
                angle: 135,
                colors: [[this.c().primary, 0.0], [this.c().accent, 1.0]]
              })
              .alignContent(Alignment.Center)

              Column({ space: 2 }) {
                Text(this.item.author)
                  .fontSize(14)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.c().text)
                Text(this.connected ? '校园集市 · 实时在线' : '校园集市 · 离线')
                  .fontSize(10)
                  .fontColor(this.c().faint)
              }
              .alignItems(HorizontalAlign.Start)

              Blank()

              // 点赞
              Row({ space: 5 }) {
                Text(this.liked ? '❤️' : '🤍').fontSize(14)
                Text((this.liked ? '已赞 ' : '点赞 ') + this.likes)
                  .fontSize(12)
                  .fontColor(this.liked ? this.c().danger : this.c().sub)
              }
              .padding({ left: 12, right: 12, top: 7, bottom: 7 })
              .backgroundColor(this.liked ? withAlpha(this.c().danger, 0.1) : this.c().cardAlt)
              .borderRadius(999)
              .onClick(() => {
                this.toggleLike();
              })
            }
            .width('100%')

            // 描述
            if (this.item.desc.length > 0) {
              Text(this.item.desc)
                .fontSize(14)
                .fontColor(this.c().text)
                .lineHeight(22)
                .width('100%')
            }

            // 联系方式
            Column({ space: 4 }) {
              Text('联系方式')
                .fontSize(10)
                .fontColor(this.c().sub)
                .width('100%')
              Text(this.item.contact.length > 0 ? this.item.contact : '对方没有留下联系方式，可以在下面留言')
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.c().primary)
                .width('100%')
            }
            .width('100%')
            .padding(12)
            .backgroundColor(this.c().primarySoft)
            .borderRadius(11)
            .alignItems(HorizontalAlign.Start)
          }
          .width('100%')
          .padding(16)
          .backgroundColor(this.c().card)
          .borderRadius(RADIUS_CARD)
          .shadow(cardShadow(this.c(), 1))
          .alignItems(HorizontalAlign.Start)

          // 留言
          Column({ space: 8 }) {
            SectionTitle({
              title: '留言 ' + this.comments.length,
              action: this.connected ? '实时刷新中' : '离线',
              mainColor: this.c().text,
              subColor: this.c().faint
            })

            if (this.comments.length === 0) {
              EmptyBox({ icon: '💬', text: '还没有留言，来问一句吧', subColor: this.c().faint })
            } else {
              Column() {
                ForEach(this.comments, (cm: RemoteComment, i: number) => {
                  if (i > 0) {
                    Divider().color(this.c().line).strokeWidth(0.5)
                  }
                  this.CommentRow(cm)
                }, (cm: RemoteComment) => cm.id)
              }
              .width('100%')
              .padding({ left: 14, right: 14, top: 4, bottom: 4 })
              .backgroundColor(this.c().card)
              .borderRadius(RADIUS_CARD)
            }
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)

          Column().height(12)
        }
        .width('100%')
        .padding({ left: 16, right: 16 })
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .align(Alignment.Top)

      // 底部留言输入
      Row({ space: 8 }) {
        TextInput({ placeholder: this.connected ? '问一句，比如：还在吗？' : '未连接集市服务器，暂时不能留言', text: this.input })
          .fontSize(13)
          .fontColor(this.c().text)
          .placeholderColor(this.c().faint)
          .backgroundColor(this.c().cardAlt)
          .borderRadius(11)
          .height(40)
          .padding({ left: 12, right: 12 })
          .layoutWeight(1)
          .onChange((v: string) => {
            this.input = v;
          })
        Text(this.sending ? '发送中' : '发送')
          .fontSize(13)
          .fontColor(this.c().onPrimary)
          .backgroundColor(this.c().primary)
          .padding({ left: 16, right: 16, top: 10, bottom: 10 })
          .borderRadius(11)
          .opacity(this.connected ? 1 : 0.5)
          .onClick(() => {
            this.sendComment();
          })
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 8, bottom: 12 })

      Column().height(6)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.c().bg)
  }
}