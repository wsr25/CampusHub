import { router, promptAction } from '@kit.ArkUI';
import { TaskItem } from '../model/Models';
import { Store } from '../db/Store';
import { Palette, paletteOf, RADIUS_CARD } from '../common/Theme';
import { EditBus, bumpData } from '../common/EditBus';
import { formatMDHM, deadlineText } from '../common/DateUtil';

const PRESETS: string[] = ['今晚 22:00', '明天 22:00', '后天 22:00', '3 天后', '一周后', '两周后'];
const PRIORITIES: string[] = ['低', '中', '高'];

@Entry
@Component
struct TaskEditPage {
  @StorageProp('darkMode') darkMode: boolean = false;
  @StorageProp('accent') accent: string = 'blue';

  @State taskId: number = 0;
  @State title: string = '';
  @State detail: string = '';
  @State courseName: string = '';
  @State dueAt: number = 0;
  @State priority: number = 1;
  @State done: boolean = false;
  @State preset: number = -1;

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
    this.taskId = EditBus.taskId;
    if (this.taskId > 0) {
      this.load();
    } else {
      this.applyPreset(1);
    }
  }

  async load(): Promise<void> {
    const t: TaskItem | undefined = await Store.taskById(this.taskId);
    if (t === undefined) {
      return;
    }
    this.title = t.title;
    this.detail = t.detail;
    this.courseName = t.courseName;
    this.dueAt = t.dueAt;
    this.priority = t.priority;
    this.done = t.done === 1;
  }

  private applyPreset(i: number): void {
    this.preset = i;
    const d: Date = new Date();
    d.setSeconds(0, 0);
    if (i === 0) {
      d.setHours(22, 0, 0, 0);
    } else if (i === 1) {
      d.setDate(d.getDate() + 1);
      d.setHours(22, 0, 0, 0);
    } else if (i === 2) {
      d.setDate(d.getDate() + 2);
      d.setHours(22, 0, 0, 0);
    } else if (i === 3) {
      d.setDate(d.getDate() + 3);
      d.setHours(22, 0, 0, 0);
    } else if (i === 4) {
      d.setDate(d.getDate() + 7);
      d.setHours(22, 0, 0, 0);
    } else {
      d.setDate(d.getDate() + 14);
      d.setHours(22, 0, 0, 0);
    }
    this.dueAt = d.getTime();
  }

  private async save(): Promise<void> {
    if (this.title.trim().length === 0) {
      promptAction.showToast({ message: '请填写作业标题' });
      return;
    }
    if (this.dueAt <= 0) {
      promptAction.showToast({ message: '请选择截止时间' });
      return;
    }
    const t: TaskItem = new TaskItem();
    t.id = this.taskId;
    t.title = this.title.trim();
    t.detail = this.detail.trim();
    t.courseName = this.courseName.trim();
    t.dueAt = this.dueAt;
    t.priority = this.priority;
    t.done = this.done ? 1 : 0;
    t.createdAt = Date.now();

    if (this.taskId > 0) {
      await Store.updateTask(t);
    } else {
      await Store.insertTask(t);
    }
    bumpData();
    promptAction.showToast({ message: '已保存' });
    router.back();
  }

  private remove(): void {
    AlertDialog.show({
      title: '删除作业',
      message: '「' + this.title + '」将被删除',
      primaryButton: { value: '取消', action: () => {
      } },
      secondaryButton: {
        value: '删除',
        fontColor: this.c().danger,
        action: () => {
          Store.deleteTask(this.taskId).then(() => {
            bumpData();
            router.back();
          });
        }
      }
    });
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
        Text(this.taskId > 0 ? '编辑作业' : '新建作业')
          .fontSize(16)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.c().text)
        Blank()
        Text('保存')
          .fontSize(14)
          .fontColor(this.c().onPrimary)
          .backgroundColor(this.c().primary)
          .padding({ left: 14, right: 14, top: 6, bottom: 6 })
          .borderRadius(9)
          .onClick(() => {
            this.save();
          })
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 12, bottom: 12 })

      Scroll() {
        Column({ space: 14 }) {
          Column({ space: 12 }) {
            this.Label('作业标题')
            TextInput({ text: this.title, placeholder: '如：操作系统实验报告三' })
              .fontSize(15)
              .fontColor(this.c().text)
              .placeholderColor(this.c().faint)
              .backgroundColor(this.c().cardAlt)
              .borderRadius(9)
              .height(44)
              .padding({ left: 12, right: 12 })
              .onChange((v: string) => {
                this.title = v;
              })

            this.Label('课程（可选）')
            TextInput({ text: this.courseName, placeholder: '如：操作系统' })
              .fontSize(14)
              .fontColor(this.c().text)
              .placeholderColor(this.c().faint)
              .backgroundColor(this.c().cardAlt)
              .borderRadius(9)
              .height(42)
              .padding({ left: 12, right: 12 })
              .onChange((v: string) => {
                this.courseName = v;
              })

            this.Label('备注（可选）')
            TextArea({ text: this.detail, placeholder: '具体要求、提交方式……' })
              .fontSize(14)
              .fontColor(this.c().text)
              .placeholderColor(this.c().faint)
              .backgroundColor(this.c().cardAlt)
              .borderRadius(9)
              .height(110)
              .padding(12)
              .onChange((v: string) => {
                this.detail = v;
              })
          }
          .width('100%')
          .padding(14)
          .backgroundColor(this.c().card)
          .borderRadius(RADIUS_CARD)
          .alignItems(HorizontalAlign.Start)

          // 截止时间
          Column({ space: 10 }) {
            Row() {
              Text('截止时间').fontSize(11).fontColor(this.c().sub)
              Blank()
              Text(this.dueAt > 0 ? formatMDHM(this.dueAt) + ' · ' + deadlineText(this.dueAt, Date.now()) : '未设置')
                .fontSize(11)
                .fontColor(this.c().primary)
            }.width('100%')

            Flex({ wrap: FlexWrap.Wrap }) {
              ForEach(PRESETS, (p: string, i: number) => {
                Text(p)
                  .fontSize(12)
                  .fontColor(this.preset === i ? this.c().onPrimary : this.c().sub)
                  .backgroundColor(this.preset === i ? this.c().primary : this.c().cardAlt)
                  .padding({ left: 12, right: 12, top: 7, bottom: 7 })
                  .borderRadius(8)
                  .margin({ right: 6, bottom: 6 })
                  .onClick(() => {
                    this.applyPreset(i);
                  })
              }, (p: string) => 'p' + p)
            }
            .width('100%')
          }
          .width('100%')
          .padding(14)
          .backgroundColor(this.c().card)
          .borderRadius(RADIUS_CARD)
          .alignItems(HorizontalAlign.Start)

          // 优先级
          Column({ space: 10 }) {
            this.Label('优先级')
            Row({ space: 8 }) {
              ForEach(PRIORITIES, (p: string, i: number) => {
                Text(p)
                  .fontSize(12)
                  .fontColor(this.priority === i ? this.c().onPrimary : this.c().sub)
                  .backgroundColor(this.priority === i ?
                    (i === 2 ? this.c().danger : (i === 1 ? this.c().warn : this.c().primary)) : this.c().cardAlt)
                  .padding({ left: 18, right: 18, top: 7, bottom: 7 })
                  .borderRadius(8)
                  .onClick(() => {
                    this.priority = i;
                  })
              }, (p: string) => 'pr' + p)
            }
          }
          .width('100%')
          .padding(14)
          .backgroundColor(this.c().card)
          .borderRadius(RADIUS_CARD)
          .alignItems(HorizontalAlign.Start)

          if (this.taskId > 0) {
            Row() {
              Text('已完成').fontSize(14).fontColor(this.c().text)
              Blank()
              Toggle({ type: ToggleType.Switch, isOn: this.done })
                .selectedColor(this.c().primary)
                .onChange((isOn: boolean) => {
                  this.done = isOn;
                })
            }
            .width('100%')
            .padding(14)
            .backgroundColor(this.c().card)
            .borderRadius(RADIUS_CARD)

            Text('删除这条作业')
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