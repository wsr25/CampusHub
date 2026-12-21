import { router, promptAction } from '@kit.ArkUI';
import { CampusItem, Room, itemKindText } from '../model/Models';
import { Store } from '../db/Store';
import { Palette, paletteOf, RADIUS_CARD, courseColor, cardShadow, withAlpha } from '../common/Theme';
import { EmptyBox, TagPill } from '../component/Common';
import { weekdayCN, dayOfWeek, timeAgo } from '../common/DateUtil';
import { SLOT_START, SLOT_END } from '../common/Slot';
import { EditBus } from '../common/EditBus';
import { MarketApi, ItemsResp, LikeResp } from '../service/MarketApi';

const SEGS: string[] = ['二手集市', '失物招领', '空教室'];
const DAYS: number[] = [1, 2, 3, 4, 5, 6, 7];
const SLOTS: number[] = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12];
const FILTER_CATS: string[] = ['全部', '图书', '电器', '数码', '交通', '日用品', '证件', '其他'];
const POLL_MS: number = 3500;
const NEW_WINDOW_MS: number = 10 * 60 * 1000;

function mkRoom(name: string, building: string, capacity: number, busy: number[]): Room {
  const r: Room = new Room();
  r.name = name;
  r.building = building;
  r.capacity = capacity;
  r.busy = busy;
  return r;
}

const ROOMS: Room[] = [
  mkRoom('A101', '教学楼 A', 60, [101, 102, 203, 204, 305, 306, 401, 402]),
  mkRoom('A203', '教学楼 A', 45, [103, 104, 301, 302, 503, 504]),
  mkRoom('A301', '教学楼 A', 90, [101, 102, 103, 104, 205, 206, 407, 408]),
  mkRoom('A305', '教学楼 A', 60, [201, 202, 503, 504, 601, 602]),
  mkRoom('B201', '信息楼 B', 80, [101, 102, 505, 506, 701, 702]),
  mkRoom('B203', '信息楼 B', 50, [203, 204, 303, 304, 605, 606]),
  mkRoom('B305', '信息楼 B', 40, [105, 106, 405, 406, 801, 802]),
  mkRoom('C401', '实验楼 C', 36, [301, 302, 303, 304, 501, 502]),
  mkRoom('C402', '实验楼 C', 36, [201, 202, 601, 602, 603, 604]),
  mkRoom('C501', '实验楼 C', 120, [401, 402, 403, 404]),
  mkRoom('D102', '外语楼 D', 55, [101, 102, 203, 204, 701, 702]),
  mkRoom('D201', '外语楼 D', 40, [301, 302, 403, 404, 803, 804]),
  mkRoom('图书馆 3F 自习室', '图书馆', 200, [101, 102, 103, 104, 201, 202, 203, 204]),
  mkRoom('图书馆 4F 研讨间', '图书馆', 12, [105, 106, 305, 306, 505, 506])
];

@Component
export struct CampusView {
  @Prop wide: boolean = false;
  @Prop cols: number = 2;
  @StorageProp('darkMode') darkMode: boolean = false;
  @StorageProp('accent') accent: string = 'blue';
  @StorageProp('dataVersion') @Watch('onData') dataVersion: number = 0;
  @StorageProp('campusSeg') @Watch('onSeg') campusSeg: number = 0;
  @StorageProp('marketUrl') @Watch('onServer') marketUrl: string = '';
  @StorageProp('deviceId') deviceId: string = '';
  @StorageProp('userName') userName: string = '同学';

  @State seg: number = 0;
  @State items: CampusItem[] = [];
  @State keyword: string = '';
  @State catIndex: number = 0;
  @State onlyMine: boolean = false;
  @State roomDay: number = dayOfWeek(Date.now());
  @State roomSlot: number = 1;

  @State connected: boolean = false;
  @State syncing: boolean = false;
  @State onlineCount: number = 0;
  @State newCount: number = 0;
  @State latestNews: string = '';
  @State nowTs: number = Date.now();

  private knownIds: string[] = [];
  private showingLocal: boolean = false;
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
    this.seg = this.campusSeg;
    this.refresh(true);
    this.pollTimer = setInterval(() => {
      this.refresh(true);
    }, POLL_MS);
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
    if (this.connected) {
      this.refresh(true);
    } else {
      this.loadLocal();
    }
  }

  onSeg(): void {
    if (this.seg !== this.campusSeg) {
      this.seg = this.campusSeg;
      this.keyword = '';
      this.catIndex = 0;
      this.onlyMine = false;
    }
  }

  onServer(): void {
    this.connected = false;
    this.showingLocal = false;
    this.knownIds = [];
    this.newCount = 0;
    this.latestNews = '';
    this.items = [];
    this.refresh(true);
  }

  // ---------- 数据同步 ----------

  private async loadLocal(): Promise<void> {
    const a: CampusItem[] = await Store.items(0);
    const b: CampusItem[] = await Store.items(1);
    const c: CampusItem[] = await Store.items(2);
    const all: CampusItem[] = a.concat(b).concat(c);
    for (let i = 0; i < all.length; i++) {
      all[i].author = this.userName;
      all[i].authorId = this.deviceId;
      all[i].fromServer = false;
    }
    this.items = all;
    this.showingLocal = true;
  }

  private async refresh(silent: boolean): Promise<void> {
    if (this.syncing) {
      return;
    }
    const base: string = MarketApi.normalizeBase(this.marketUrl);
    if (base.length === 0) {
      this.connected = false;
      if (!this.showingLocal) {
        await this.loadLocal();
      }
      return;
    }
    this.syncing = true;
    try {
      const resp: ItemsResp = await MarketApi.list(base, this.deviceId);
      const list: CampusItem[] = MarketApi.toCampusList(resp.items);
      if (!this.connected) {
        for (let i = 0; i < list.length; i++) {
          if (this.knownIds.indexOf(list[i].remoteId) < 0) {
            this.knownIds.push(list[i].remoteId);
          }
        }
        this.newCount = 0;
      } else {
        let fresh: number = 0;
        let newest: CampusItem | undefined = undefined;
        for (let i = 0; i < list.length; i++) {
          const it: CampusItem = list[i];
          if (this.knownIds.indexOf(it.remoteId) < 0) {
            this.knownIds.push(it.remoteId);
            if (it.authorId !== this.deviceId) {
              fresh++;
              if (newest === undefined || it.createdAt > newest.createdAt) {
                newest = it;
              }
            }
          }
        }
        if (fresh > 0 && newest !== undefined) {
          this.newCount += fresh;
          this.latestNews = newest.author + ' 发布了「' + newest.title + '」';
          if (silent) {
            promptAction.showToast({ message: '📢 ' + this.latestNews });
          }
        }
      }
      this.items = list;
      this.onlineCount = resp.online;
      this.connected = true;
      this.showingLocal = false;
      this.nowTs = Date.now();
    } catch (err) {
      this.connected = false;
      if (!this.showingLocal) {
        await this.loadLocal();
      }
    }
    this.syncing = false;
  }

  private visibleItems(): CampusItem[] {
    const out: CampusItem[] = [];
    const kw: string = this.keyword.trim();
    const cat: string = this.catIndex === 0 ? '' : FILTER_CATS[this.catIndex];
    for (let i = 0; i < this.items.length; i++) {
      const it: CampusItem = this.items[i];
      if (this.seg === 0 && it.kind !== 0) {
        continue;
      }
      if (this.seg === 1 && it.kind === 0) {
        continue;
      }
      if (cat.length > 0 && it.category !== cat) {
        continue;
      }
      if (this.onlyMine && it.authorId !== this.deviceId) {
        continue;
      }
      if (kw.length > 0 && it.title.indexOf(kw) < 0 && it.desc.indexOf(kw) < 0 &&
        it.category.indexOf(kw) < 0 && it.author.indexOf(kw) < 0) {
        continue;
      }
      out.push(it);
    }
    return out;
  }

  private hasFilter(): boolean {
    return this.keyword.trim().length > 0 || this.catIndex > 0 || this.onlyMine;
  }

  private isMine(it: CampusItem): boolean {
    return this.deviceId.length > 0 && it.authorId === this.deviceId;
  }

  private isNewItem(it: CampusItem): boolean {
    return it.status === 0 && this.nowTs - it.createdAt < NEW_WINDOW_MS;
  }

  private cardKey(it: CampusItem): string {
    return it.remoteId.length > 0 ? 'r' + it.remoteId : 'l' + it.id;
  }

  private imageSrc(it: CampusItem): string {
    if (it.imageUrl.length > 0) {
      return MarketApi.imageSrc(this.marketUrl, it.imageUrl);
    }
    if (it.imagePath.length > 0) {
      return 'file://' + it.imagePath;
    }
    return '';
  }

  private catEmoji(category: string): string {
    if (category === '图书') {
      return '📚';
    }
    if (category === '数码') {
      return '🎧';
    }
    if (category === '电器') {
      return '🔌';
    }
    if (category === '证件') {
      return '🪪';
    }
    if (category === '交通') {
      return '🚲';
    }
    return '🧺';
  }

  private initial(name: string): string {
    return name.length > 0 ? name.substring(0, 1) : '同';
  }

  private async toggleLike(it: CampusItem): Promise<void> {
    const base: string = MarketApi.normalizeBase(this.marketUrl);
    if (!this.connected || it.remoteId.length === 0 || base.length === 0) {
      promptAction.showToast({ message: '未连接集市服务器，暂时不能点赞' });
      return;
    }
    try {
      const r: LikeResp = await MarketApi.like(base, it.remoteId, this.deviceId);
      it.likes = r.likes;
      it.liked = r.liked;
      this.items = this.items.slice();
    } catch (err) {
      promptAction.showToast({ message: '点赞失败，请检查网络' });
    }
  }

  private openItem(it: CampusItem): void {
    if (it.remoteId.length > 0) {
      EditBus.detailItem = it;
      router.pushUrl({ url: 'pages/ItemDetailPage' });
    } else {
      EditBus.item = it;
      EditBus.itemId = it.id;
      router.pushUrl({ url: 'pages/ItemEditPage' });
    }
  }

  private showServerHelp(): void {
    AlertDialog.show({
      title: '连接校园集市服务器',
      message: '在「我的 → 设置 → 校园集市服务器」里填写地址：\n' +
        '· 模拟器：http://10.0.2.2:8787\n' +
        '· 真机：http://电脑局域网IP:8787\n' +
        '先在电脑上运行 node server/server.mjs，再点右上角状态即可重连。',
      confirm: {
        value: '知道了',
        action: () => {
        }
      }
    });
  }

  // ---------- 空教室 ----------

  private freeRooms(): Room[] {
    const out: Room[] = [];
    const key: number = this.roomDay * 100 + this.roomSlot;
    for (let i = 0; i < ROOMS.length; i++) {
      if (ROOMS[i].busy.indexOf(key) < 0) {
        out.push(ROOMS[i]);
      }
    }
    return out;
  }

  private addItem(): void {
    EditBus.resetItem(this.seg === 1 ? 1 : 0);
    router.pushUrl({ url: 'pages/ItemEditPage' });
  }

  // ---------- UI：公共 ----------

  @Builder
  SegBar() {
    Row({ space: 4 }) {
      ForEach(SEGS, (s: string, i: number) => {
        Text(s)
          .fontSize(12)
          .layoutWeight(1)
          .textAlign(TextAlign.Center)
          .fontWeight(this.seg === i ? FontWeight.Medium : FontWeight.Normal)
          .fontColor(this.seg === i ? this.c().onPrimary : this.c().sub)
          .backgroundColor(this.seg === i ? this.c().primary : Color.Transparent)
          .borderRadius(9)
          .padding({ top: 8, bottom: 8 })
          .onClick(() => {
            this.changeSeg(i);
          })
      }, (s: string) => s)
    }
    .width('100%')
    .padding(4)
    .backgroundColor(this.c().cardAlt)
    .borderRadius(13)
  }

  private changeSeg(i: number): void {
    this.seg = i;
    this.keyword = '';
    this.catIndex = 0;
    this.onlyMine = false;
  }

  @Builder
  CatChip(label: string, index: number) {
    Text(label)
      .fontSize(11)
      .fontColor(this.catIndex === index ? this.c().primary : this.c().sub)
      .fontWeight(this.catIndex === index ? FontWeight.Medium : FontWeight.Normal)
      .backgroundColor(this.catIndex === index ? this.c().primarySoft : this.c().card)
      .borderRadius(9)
      .border({ width: 1, color: this.catIndex === index ? withAlpha(this.c().primary, 0.25) : this.c().line })
      .padding({ left: 11, right: 11, top: 6, bottom: 6 })
      .onClick(() => {
        this.catIndex = index;
      })
  }

  @Builder
  ItemCard(it: CampusItem) {
    Column() {
      Stack({ alignContent: Alignment.TopStart }) {
        if (this.imageSrc(it).length > 0) {
          Image(this.imageSrc(it))
            .width('100%')
            .aspectRatio(1.15)
            .objectFit(ImageFit.Cover)
            .borderRadius({ topLeft: 14, topRight: 14 })
        } else {
          Column() {
            Text(this.catEmoji(it.category))
              .fontSize(30)
          }
          .width('100%')
          .aspectRatio(1.15)
          .justifyContent(FlexAlign.Center)
          .backgroundColor(this.c().cardAlt)
          .borderRadius({ topLeft: 14, topRight: 14 })
        }

        Row({ space: 4 }) {
          if (it.status === 1) {
            Text('已完成')
              .fontSize(9)
              .fontColor('#FFFFFF')
              .backgroundColor('#CC2F3542')
              .padding({ left: 6, right: 6, top: 3, bottom: 3 })
              .borderRadius(6)
          } else if (this.isNewItem(it)) {
            Text('NEW')
              .fontSize(9)
              .fontColor('#FFFFFF')
              .backgroundColor(this.c().primary)
              .padding({ left: 6, right: 6, top: 3, bottom: 3 })
              .borderRadius(6)
          }
          if (this.isMine(it)) {
            Text('我的')
              .fontSize(9)
              .fontColor(this.c().primary)
              .backgroundColor(this.c().primarySoft)
              .padding({ left: 6, right: 6, top: 3, bottom: 3 })
              .borderRadius(6)
          }
        }
        .margin(8)
      }

      Column({ space: 6 }) {
        Text(it.title)
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.c().text)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')

        Row() {
          if (it.kind === 0) {
            Text('¥' + it.price)
              .fontSize(16)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.c().danger)
          } else {
            TagPill({
              text: itemKindText(it.kind),
              bg: it.kind === 1 ? '#1AD94B4B' : '#1A2FA36B',
              fg: it.kind === 1 ? this.c().danger : this.c().success,
              textSize: 10
            })
          }
          Blank()
          Text(timeAgo(it.createdAt, this.nowTs))
            .fontSize(9)
            .fontColor(this.c().faint)
        }
        .width('100%')

        Text(it.desc.length > 0 ? it.desc : '暂无描述')
          .fontSize(10)
          .fontColor(this.c().sub)
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')

        Row({ space: 6 }) {
          Stack() {
            Text(this.initial(it.author))
              .fontSize(9)
              .fontColor(this.c().primary)
              .fontWeight(FontWeight.Bold)
          }
          .width(18)
          .height(18)
          .borderRadius(6)
          .backgroundColor(this.c().primarySoft)
          .alignContent(Alignment.Center)

          Text(it.author)
            .fontSize(10)
            .fontColor(this.c().sub)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)

          Row({ space: 3 }) {
            Text(it.liked ? '❤️' : '🤍').fontSize(10)
            Text(it.likes > 0 ? it.likes + '' : '赞')
              .fontSize(9)
              .fontColor(it.liked ? this.c().danger : this.c().faint)
          }
          .padding({ left: 6, right: 6, top: 3, bottom: 3 })
          .backgroundColor(it.liked ? withAlpha(this.c().danger, 0.1) : this.c().cardAlt)
          .borderRadius(8)
          .onClick(() => {
            this.toggleLike(it);
          })

          if (it.commentsCount > 0) {
            Text('💬 ' + it.commentsCount)
              .fontSize(9)
              .fontColor(this.c().faint)
          }
        }
        .width('100%')
      }
      .alignItems(HorizontalAlign.Start)
      .padding(10)
    }
    .width('100%')
    .backgroundColor(this.c().card)
    .borderRadius(14)
    .border({ width: 1, color: this.c().isDark ? '#14FFFFFF' : '#0A1B3A5C' })
    .shadow(cardShadow(this.c(), 1))
    .onClick(() => {
      this.openItem(it);
    })
  }

  @Builder
  RoomFinder() {
    Column({ space: 12 }) {
      Column({ space: 8 }) {
        Text('选择星期')
          .fontSize(12)
          .fontColor(this.c().sub)
          .width('100%')
        Row({ space: 5 }) {
          ForEach(DAYS, (d: number) => {
            Text(weekdayCN(d).substring(1))
              .fontSize(12)
              .layoutWeight(1)
              .textAlign(TextAlign.Center)
              .padding({ top: 7, bottom: 7 })
              .fontColor(this.roomDay === d ? this.c().onPrimary : this.c().sub)
              .backgroundColor(this.roomDay === d ? this.c().primary : this.c().cardAlt)
              .borderRadius(8)
              .onClick(() => {
                this.roomDay = d;
              })
          }, (d: number) => 'rd' + d)
        }
        .width('100%')
      }

      Column({ space: 8 }) {
        Text('选择节次')
          .fontSize(12)
          .fontColor(this.c().sub)
          .width('100%')
        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(SLOTS, (s: number) => {
            Text('第' + s + '节')
              .fontSize(11)
              .padding({ left: 9, right: 9, top: 6, bottom: 6 })
              .fontColor(this.roomSlot === s ? this.c().onPrimary : this.c().sub)
              .backgroundColor(this.roomSlot === s ? this.c().primary : this.c().cardAlt)
              .borderRadius(8)
              .margin({ right: 5, bottom: 5 })
              .onClick(() => {
                this.roomSlot = s;
              })
          }, (s: number) => 'rs' + s)
        }
        .width('100%')
      }

      Row() {
        Text('空闲教室')
          .fontSize(14)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.c().text)
        Blank()
        Text(SLOT_START[this.roomSlot - 1] + '-' + SLOT_END[this.roomSlot - 1] + ' · 共 ' + this.freeRooms().length + ' 间')
          .fontSize(10)
          .fontColor(this.c().faint)
      }
      .width('100%')

      if (this.freeRooms().length === 0) {
        EmptyBox({ icon: '🚪', text: '这个时段没有空闲教室', subColor: this.c().faint })
      } else {
        Flex({ wrap: FlexWrap.Wrap }) {
          ForEach(this.freeRooms(), (r: Room, i: number) => {
            Column({ space: 3 }) {
              Text(r.name)
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor(courseColor(i))
              Text(r.building + ' · ' + r.capacity + '座')
                .fontSize(9)
                .fontColor(this.c().sub)
            }
            .alignItems(HorizontalAlign.Start)
            .width(this.wide ? '23%' : '31%')
            .padding(10)
            .margin({ right: 6, bottom: 6 })
            .backgroundColor(this.c().cardAlt)
            .borderRadius(10)
          }, (r: Room) => 'room' + r.name)
        }
        .width('100%')
      }
    }
    .width('100%')
    .padding(14)
    .backgroundColor(this.c().card)
    .borderRadius(RADIUS_CARD)
    .shadow(cardShadow(this.c(), 1))
    .alignItems(HorizontalAlign.Start)
  }

  build() {
    Column() {
      // 头部
      Row({ space: 8 }) {
        Column({ space: 4 }) {
          Text('校园集市')
            .fontSize(this.wide ? 24 : 20)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.c().text)
          Text(this.connected ? ('实时同步中 · ' + this.onlineCount + ' 位同学在线') : '二手 · 失物招领 · 空教室')
            .fontSize(11)
            .fontColor(this.c().sub)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Row({ space: 5 }) {
          Column()
            .width(7)
            .height(7)
            .borderRadius(4)
            .backgroundColor(this.connected ? this.c().success : this.c().faint)
          Text(this.connected ? '实时在线' : (this.syncing ? '连接中' : '本机模式'))
            .fontSize(10)
            .fontColor(this.connected ? this.c().success : this.c().sub)
        }
        .padding({ left: 9, right: 9, top: 6, bottom: 6 })
        .backgroundColor(this.c().card)
        .borderRadius(999)
        .border({ width: 1, color: this.connected ? withAlpha(this.c().success, 0.35) : this.c().line })
        .onClick(() => {
          if (this.connected) {
            this.refresh(false);
            promptAction.showToast({ message: '已刷新' });
          } else {
            this.showServerHelp();
          }
        })

        if (this.seg !== 2) {
          Row({ space: 4 }) {
            Text('＋')
              .fontSize(18)
              .fontColor(this.c().onPrimary)
            Text(this.seg === 0 ? '发布' : '登记')
              .fontSize(13)
              .fontColor(this.c().onPrimary)
          }
          .padding({ left: 12, right: 12, top: 7, bottom: 7 })
          .backgroundColor(this.c().primary)
          .borderRadius(12)
          .onClick(() => {
            this.addItem();
          })
        }
      }
      .width('100%')
      .padding({ left: this.wide ? 24 : 16, right: this.wide ? 24 : 16, top: 14, bottom: 10 })

      Column({ space: 10 }) {
        this.SegBar()

        if (this.seg !== 2) {
          // 搜索
          Row({ space: 8 }) {
            Text('🔍').fontSize(13)
            TextInput({ placeholder: '搜索标题、描述、分类或同学', text: this.keyword })
              .fontSize(13)
              .fontColor(this.c().text)
              .placeholderColor(this.c().faint)
              .backgroundColor(Color.Transparent)
              .layoutWeight(1)
              .padding(0)
              .onChange((v: string) => {
                this.keyword = v;
              })
          }
          .width('100%')
          .padding({ left: 12, right: 12, top: 6, bottom: 6 })
          .backgroundColor(this.c().card)
          .borderRadius(10)

          // 分类筛选 + 只看我的
          Scroll() {
            Row({ space: 6 }) {
              ForEach(FILTER_CATS, (cat: string, i: number) => {
                this.CatChip(cat, i)
              }, (cat: string) => 'fc' + cat)

              Text(this.onlyMine ? '✓ 只看我的' : '只看我的')
                .fontSize(11)
                .fontColor(this.onlyMine ? this.c().onPrimary : this.c().sub)
                .backgroundColor(this.onlyMine ? this.c().primary : this.c().card)
                .borderRadius(9)
                .border({ width: 1, color: this.onlyMine ? this.c().primary : this.c().line })
                .padding({ left: 11, right: 11, top: 6, bottom: 6 })
                .onClick(() => {
                  this.onlyMine = !this.onlyMine;
                })
            }
          }
          .scrollable(ScrollDirection.Horizontal)
          .scrollBar(BarState.Off)
          .width('100%')
          .align(Alignment.Start)

          if (this.newCount > 0) {
            Row({ space: 8 }) {
              Text('🔔').fontSize(13)
              Text('有 ' + this.newCount + ' 条新内容：' + this.latestNews)
                .fontSize(11)
                .fontColor(this.c().primary)
                .layoutWeight(1)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
              Text('知道了')
                .fontSize(10)
                .fontColor(this.c().primary)
            }
            .width('100%')
            .padding({ left: 12, right: 12, top: 9, bottom: 9 })
            .backgroundColor(this.c().primarySoft)
            .borderRadius(12)
            .onClick(() => {
              this.newCount = 0;
            })
          }

          if (!this.connected) {
            Row({ space: 8 }) {
              Text('📡').fontSize(12)
              Text('本机模式：未连上集市服务器，看到的是本机内容。点这里看怎么连接')
                .fontSize(10)
                .fontColor(this.c().sub)
                .layoutWeight(1)
            }
            .width('100%')
            .padding({ left: 12, right: 12, top: 8, bottom: 8 })
            .backgroundColor(this.c().cardAlt)
            .borderRadius(10)
            .onClick(() => {
              this.showServerHelp();
            })
          }
        }

        Scroll() {
          Column({ space: 12 }) {
            if (this.seg === 2) {
              this.RoomFinder()
            } else {
              if (this.visibleItems().length === 0) {
                Column() {
                  EmptyBox({
                    icon: this.hasFilter() ? '🔎' : '🧺',
                    text: this.hasFilter() ? '没有找到符合条件的内容' : '还没有内容，点右上角发布',
                    subColor: this.c().faint
                  })
                }
                .width('100%')
                .backgroundColor(this.c().card)
                .borderRadius(RADIUS_CARD)
              } else {
                Flex({ wrap: FlexWrap.Wrap }) {
                  ForEach(this.visibleItems(), (it: CampusItem) => {
                    Column() {
                      this.ItemCard(it)
                    }
                    .width(this.cols === 4 ? '23.2%' : (this.cols === 3 ? '31.2%' : '48.2%'))
                    .margin({ right: 8, bottom: 8 })
                  }, (it: CampusItem) => this.cardKey(it))
                }
                .width('100%')
              }
            }
            Column().height(12)
          }
          .width('100%')
        }
        .layoutWeight(1)
        .scrollBar(BarState.Off)
        .align(Alignment.Top)
      }
      .layoutWeight(1)
      .padding({ left: this.wide ? 24 : 16, right: this.wide ? 24 : 16, bottom: 12 })
    }
    .width('100%')
    .height('100%')
  }
}