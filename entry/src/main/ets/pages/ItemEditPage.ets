import { router, promptAction } from '@kit.ArkUI';
import { CampusItem, itemKindText, ITEM_CATEGORIES } from '../model/Models';
import { Store } from '../db/Store';
import { Palette, paletteOf, RADIUS_CARD } from '../common/Theme';
import { EditBus, bumpData } from '../common/EditBus';
import { Media } from '../service/Media';
import { MarketApi } from '../service/MarketApi';

const KINDS: string[] = ['二手', '失物', '招领'];

@Entry
@Component
struct ItemEditPage {
  @StorageProp('darkMode') darkMode: boolean = false;
  @StorageProp('accent') accent: string = 'blue';
  @StorageProp('marketUrl') marketUrl: string = '';
  @StorageProp('deviceId') deviceId: string = '';
  @StorageProp('userName') userName: string = '同学';

  @State itemId: number = 0;
  @State remoteId: string = '';
  @State remoteImage: string = '';
  @State kind: number = 0;
  @State title: string = '';
  @State desc: string = '';
  @State price: string = '';
  @State contact: string = '';
  @State categoryIndex: number = 6;
  @State imagePath: string = '';
  @State status: number = 0;
  @State busy: boolean = false;
  @State saving: boolean = false;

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
    const src: CampusItem | undefined = EditBus.item;
    if (src !== undefined) {
      this.fillFrom(src);
      return;
    }
    this.itemId = EditBus.itemId;
    this.kind = EditBus.itemKind;
    if (this.itemId > 0) {
      this.load();
    }
  }

  private fillFrom(it: CampusItem): void {
    this.itemId = it.id;
    this.remoteId = it.remoteId;
    this.remoteImage = it.imageUrl;
    this.kind = it.kind;
    this.title = it.title;
    this.desc = it.desc;
    this.price = it.price > 0 ? it.price + '' : '';
    this.contact = it.contact;
    this.imagePath = it.imagePath;
    this.status = it.status;
    const idx: number = ITEM_CATEGORIES.indexOf(it.category);
    this.categoryIndex = idx >= 0 ? idx : 6;
  }

  async load(): Promise<void> {
    const it: CampusItem | undefined = await Store.itemById(this.itemId);
    if (it === undefined) {
      return;
    }
    this.fillFrom(it);
  }

  private previewSrc(): string {
    if (this.imagePath.length > 0) {
      return 'file://' + this.imagePath;
    }
    if (this.remoteImage.length > 0) {
      return MarketApi.imageSrc(this.marketUrl, this.remoteImage);
    }
    return '';
  }

  private async pick(fromCamera: boolean): Promise<void> {
    if (this.busy) {
      return;
    }
    this.busy = true;
    try {
      const path: string = fromCamera ? await Media.takePhoto() : await Media.pickOneImage();
      if (path.length > 0) {
        this.imagePath = path;
      }
    } catch (err) {
      promptAction.showToast({ message: '取图失败，请检查权限' });
    }
    this.busy = false;
  }

  private buildItem(): CampusItem {
    const it: CampusItem = new CampusItem();
    it.id = this.itemId;
    it.remoteId = this.remoteId;
    it.kind = this.kind;
    it.title = this.title.trim();
    it.desc = this.desc.trim();
    it.price = this.kind === 0 ? Number(this.price) : 0;
    it.contact = this.contact.trim();
    it.category = ITEM_CATEGORIES[this.categoryIndex];
    it.imagePath = this.imagePath;
    it.imageUrl = this.remoteImage;
    it.status = this.status;
    it.author = this.userName;
    it.authorId = this.deviceId;
    it.createdAt = Date.now();
    return it;
  }

  private async saveLocal(it: CampusItem): Promise<void> {
    if (this.itemId > 0 && this.remoteId.length === 0) {
      await Store.updateItem(it);
    } else {
      await Store.insertItem(it);
    }
  }

  private async save(): Promise<void> {
    if (this.saving) {
      return;
    }
    if (this.title.trim().length === 0) {
      promptAction.showToast({ message: '请填写标题' });
      return;
    }
    this.saving = true;
    const it: CampusItem = this.buildItem();
    const base: string = MarketApi.normalizeBase(this.marketUrl);
    const isRemoteEdit: boolean = this.remoteId.length > 0;

    if (base.length > 0) {
      try {
        if (this.imagePath.length > 0) {
          const uploaded: string = await MarketApi.upload(base, this.imagePath, this.remoteImage);
          if (uploaded.length > 0) {
            it.imageUrl = uploaded;
          }
        }
        if (isRemoteEdit) {
          await MarketApi.update(base, it, this.deviceId);
          promptAction.showToast({ message: '已保存修改' });
        } else {
          await MarketApi.create(base, it, this.deviceId);
          promptAction.showToast({ message: '已发布，同学们马上就能看到' });
        }
        bumpData();
        this.saving = false;
        router.back();
        return;
      } catch (err) {
        if (isRemoteEdit) {
          promptAction.showToast({ message: '服务器连接失败，修改未保存' });
          this.saving = false;
          return;
        }
        promptAction.showToast({ message: '未连上服务器，先保存在本机' });
      }
    }

    await this.saveLocal(it);
    bumpData();
    this.saving = false;
    router.back();
  }

  private remove(): void {
    AlertDialog.show({
      title: '删除内容',
      message: '「' + this.title + '」将被删除',
      primaryButton: { value: '取消', action: () => {
      } },
      secondaryButton: {
        value: '删除',
        fontColor: this.c().danger,
        action: () => {
          this.doRemove();
        }
      }
    });
  }

  private async doRemove(): Promise<void> {
    const base: string = MarketApi.normalizeBase(this.marketUrl);
    if (this.remoteId.length > 0 && base.length > 0) {
      try {
        await MarketApi.remove(base, this.remoteId, this.deviceId);
      } catch (err) {
        promptAction.showToast({ message: '删除失败，请检查网络' });
        return;
      }
    } else if (this.itemId > 0 && this.remoteId.length === 0) {
      await Store.deleteItem(this.itemId);
    }
    bumpData();
    router.back();
  }

  @Builder
  Label(text: string) {
    Text(text).fontSize(11).fontColor(this.c().sub).width('100%')
  }

  build() {
    Column() {
      Row() {
        Text('‹ 返回')
          .fontSize(14)
          .fontColor(this.c().sub)
          .onClick(() => {
            router.back();
          })
        Blank()
        Text((this.itemId > 0 || this.remoteId.length > 0) ? '编辑内容' : ('发布' + itemKindText(this.kind)))
          .fontSize(16)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.c().text)
        Blank()
        Text('发布')
          .fontSize(14)
          .fontColor(this.c().onPrimary)
          .backgroundColor(this.c().primary)
          .padding({ left: 14, right: 14, top: 6, bottom: 6 })
          .borderRadius(9)
          .opacity(this.saving ? 0.6 : 1)
          .onClick(() => {
            this.save();
          })
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 12, bottom: 12 })

      Scroll() {
        Column({ space: 14 }) {
          // 图片
          Column({ space: 10 }) {
            if (this.previewSrc().length > 0) {
              Stack({ alignContent: Alignment.TopEnd }) {
                Image(this.previewSrc())
                  .width('100%')
                  .height(180)
                  .objectFit(ImageFit.Cover)
                  .borderRadius(12)
                Text('✕')
                  .fontSize(12)
                  .fontColor('#FFFFFF')
                  .backgroundColor('#99000000')
                  .borderRadius(11)
                  .width(22)
                  .height(22)
                  .textAlign(TextAlign.Center)
                  .margin(8)
                  .onClick(() => {
                    this.imagePath = '';
                    this.remoteImage = '';
                  })
              }
              .width('100%')
            } else {
              Column({ space: 6 }) {
                Text('🖼').fontSize(28)
                Text('添加一张图片会让内容更可信')
                  .fontSize(10)
                  .fontColor(this.c().faint)
              }
              .width('100%')
              .height(120)
              .justifyContent(FlexAlign.Center)
              .backgroundColor(this.c().cardAlt)
              .borderRadius(12)
            }

            Row({ space: 10 }) {
              Text('拍照')
                .fontSize(13)
                .fontColor(this.c().primary)
                .backgroundColor(this.c().primarySoft)
                .padding({ left: 18, right: 18, top: 8, bottom: 8 })
                .borderRadius(9)
                .onClick(() => {
                  this.pick(true);
                })
              Text('从相册选')
                .fontSize(13)
                .fontColor(this.c().primary)
                .backgroundColor(this.c().primarySoft)
                .padding({ left: 18, right: 18, top: 8, bottom: 8 })
                .borderRadius(9)
                .onClick(() => {
                  this.pick(false);
                })
              Blank()
              if (this.busy) {
                LoadingProgress().width(18).height(18).color(this.c().primary)
              }
            }
            .width('100%')
          }
          .width('100%')
          .padding(14)
          .backgroundColor(this.c().card)
          .borderRadius(RADIUS_CARD)
          .alignItems(HorizontalAlign.Start)

          // 类型
          Column({ space: 10 }) {
            this.Label('类型')
            Row({ space: 8 }) {
              ForEach(KINDS, (k: string, i: number) => {
                Text(k)
                  .fontSize(12)
                  .fontColor(this.kind === i ? this.c().onPrimary : this.c().sub)
                  .backgroundColor(this.kind === i ? this.c().primary : this.c().cardAlt)
                  .padding({ left: 16, right: 16, top: 7, bottom: 7 })
                  .borderRadius(8)
                  .onClick(() => {
                    this.kind = i;
                  })
              }, (k: string) => 'k' + k)
            }
          }
          .width('100%')
          .padding(14)
          .backgroundColor(this.c().card)
          .borderRadius(RADIUS_CARD)
          .alignItems(HorizontalAlign.Start)

          // 基本信息
          Column({ space: 12 }) {
            this.Label('标题')
            TextInput({ text: this.title, placeholder: this.kind === 0 ? '如：考研数学全套资料' : '如：丢失校园卡' })
              .fontSize(14)
              .fontColor(this.c().text)
              .placeholderColor(this.c().faint)
              .backgroundColor(this.c().cardAlt)
              .borderRadius(9)
              .height(42)
              .padding({ left: 12, right: 12 })
              .onChange((v: string) => {
                this.title = v;
              })

            if (this.kind === 0) {
              this.Label('价格（元）')
              TextInput({ text: this.price, placeholder: '0' })
                .type(InputType.NUMBER_DECIMAL)
                .fontSize(14)
                .fontColor(this.c().text)
                .placeholderColor(this.c().faint)
                .backgroundColor(this.c().cardAlt)
                .borderRadius(9)
                .height(42)
                .padding({ left: 12, right: 12 })
                .onChange((v: string) => {
                  this.price = v;
                })
            }

            this.Label('描述')
            TextArea({ text: this.desc, placeholder: '成色、丢失地点、特征……' })
              .fontSize(14)
              .fontColor(this.c().text)
              .placeholderColor(this.c().faint)
              .backgroundColor(this.c().cardAlt)
              .borderRadius(9)
              .height(100)
              .padding(12)
              .onChange((v: string) => {
                this.desc = v;
              })

            this.Label('联系方式')
            TextInput({ text: this.contact, placeholder: '微信 / QQ / 电话' })
              .fontSize(14)
              .fontColor(this.c().text)
              .placeholderColor(this.c().faint)
              .backgroundColor(this.c().cardAlt)
              .borderRadius(9)
              .height(42)
              .padding({ left: 12, right: 12 })
              .onChange((v: string) => {
                this.contact = v;
              })
          }
          .width('100%')
          .padding(14)
          .backgroundColor(this.c().card)
          .borderRadius(RADIUS_CARD)
          .alignItems(HorizontalAlign.Start)

          // 分类
          Column({ space: 10 }) {
            this.Label('分类')
            Flex({ wrap: FlexWrap.Wrap }) {
              ForEach(ITEM_CATEGORIES, (cat: string, i: number) => {
                Text(cat)
                  .fontSize(12)
                  .fontColor(this.categoryIndex === i ? this.c().onPrimary : this.c().sub)
                  .backgroundColor(this.categoryIndex === i ? this.c().primary : this.c().cardAlt)
                  .padding({ left: 12, right: 12, top: 6, bottom: 6 })
                  .borderRadius(8)
                  .margin({ right: 6, bottom: 6 })
                  .onClick(() => {
                    this.categoryIndex = i;
                  })
              }, (cat: string) => 'c' + cat)
            }
            .width('100%')
          }
          .width('100%')
          .padding(14)
          .backgroundColor(this.c().card)
          .borderRadius(RADIUS_CARD)
          .alignItems(HorizontalAlign.Start)

          if (this.itemId > 0 || this.remoteId.length > 0) {
            Row() {
              Text('已结束 / 已出手').fontSize(14).fontColor(this.c().text)
              Blank()
              Toggle({ type: ToggleType.Switch, isOn: this.status === 1 })
                .selectedColor(this.c().primary)
                .onChange((isOn: boolean) => {
                  this.status = isOn ? 1 : 0;
                })
            }
            .width('100%')
            .padding(14)
            .backgroundColor(this.c().card)
            .borderRadius(RADIUS_CARD)

            Text('删除这条内容')
              .fontSize(13)
              .fontColor(this.c().danger)
              .width('100%')
              .textAlign(TextAlign.Center)
              .padding(14)
              .backgroundColor(this.c().card)
              .borderRadius(RADIUS_CARD)
              .onClick(() => {
                this.remove();
              })
          }

          Column().height(24)
        }
        .width('100%')
        .padding({ left: 16, right: 16 })
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .align(Alignment.Top)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.c().bg)
  }
}