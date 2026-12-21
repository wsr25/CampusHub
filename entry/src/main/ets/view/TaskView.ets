import { router, promptAction } from '@kit.ArkUI';
import { TaskItem, priorityText } from '../model/Models';
import { Store } from '../db/Store';
import { Palette, paletteOf, RADIUS_CARD, cardShadow, withAlpha } from '../common/Theme';
import { SectionTitle, EmptyBox, TagPill } from '../component/Common';
import { deadlineText, formatMDHM } from '../common/DateUtil';
import { EditBus, bumpData } from '../common/EditBus';

const FILTERS: string[] = ['全部', '未完成', '已完成', '已逾期'];

@Component
export struct TaskView {
  @Prop wide: boolean = false;
  @StorageProp('darkMode') darkMode: boolean = false;
  @StorageProp('accent') accent: string = 'blue';
  @StorageProp('dataVersion') @Watch('onData') dataVersion: number = 0;

  @State tasks: TaskItem[] = [];
  @State filter: number = 0;
  @State keyword: string = '';
  @State nowTs: number = Date.now();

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
    this.load();
  }

  onData(): void {
    this.load();
  }

  async load(): Promise<void> {
    this.tasks = await Store.tasks();
    this.nowTs = Date.now();
  }

  private filtered(): TaskItem[] {
    const kw: string = this.keyword.trim().toLowerCase();
    const list: TaskItem[] = [];
    for (let i = 0; i < this.tasks.length; i++) {
      const t: TaskItem = this.tasks[i];
      let hit: boolean = false;
      if (this.filter === 0) {
        hit = true;
      } else if (this.filter === 1) {
        hit = t.done === 0;
      } else if (this.filter === 2) {
        hit = t.done === 1;
      } else {
        hit = t.done === 0 && t.dueAt < this.nowTs;
      }
      if (hit && kw.length > 0) {
        const hay: string = (t.title + ' ' + t.courseName + ' ' + t.detail).toLowerCase();
        hit = hay.indexOf(kw) >= 0;
      }
      if (hit) {
        list.push(t);
      }
    }
    return list;
  }

  private doneCount(): number {
    let n: number = 0;
    for (let i = 0; i < this.tasks.length; i++) {
      if (this.tasks[i].done === 1) {
        n++;
      }
    }
    return n;
  }

  private progressPct(): number {
    if (this.tasks.length === 0) {
      return 0;
    }
    return Math.round(this.doneCount() / this.tasks.length * 100);
  }

  private pendingCount(): number {
    let n: number = 0;
    for (let i = 0; i < this.tasks.length; i++) {
      if (this.tasks[i].done === 0) {
        n++;
      }
    }
    return n;
  }

  private overdueCount(): number {
    let n: number = 0;
    for (let i = 0; i < this.tasks.length; i++) {
      if (this.tasks[i].done === 0 && this.tasks[i].dueAt < this.nowTs) {
        n++;
      }
    }
    return n;
  }

  private dueColor(t: TaskItem): string {
    if (t.done === 1) {
      return this.c().faint;
    }
    if (t.dueAt < this.nowTs) {
      return this.c().danger;
    }
    if (t.dueAt - this.nowTs < 86400000) {
      return this.c().warn;
    }
    return this.c().sub;
  }

  private async toggle(t: TaskItem): Promise<void> {
    await Store.setTaskDone(t.id, t.done === 1 ? 0 : 1);
    bumpData();
    promptAction.showToast({ message: t.done === 1 ? '已恢复为未完成' : '已完成，干得漂亮' });
  }

  private remove(t: TaskItem): void {
    AlertDialog.show({
      title: '删除作业',
      message: '「' + t.title + '」将被永久删除',
      primaryButton: {
        value: '取消',
        action: () => {
        }
      },
      secondaryButton: {
        value: '删除',
        fontColor: this.c().danger,
        action: () => {
          Store.deleteTask(t.id).then(() => {
            bumpData();
            promptAction.showToast({ message: '已删除' });
          });
        }
      }
    });
  }

  @Builder
  TaskRow(t: TaskItem) {
    Row({ space: 12 }) {
      Stack() {
        if (t.done === 1) {
          Text('✓')
            .fontSize(12)
            .fontColor(this.c().onPrimary)
        }
      }
      .width(22)
      .height(22)
      .borderRadius(11)
      .backgroundColor(t.done === 1 ? this.c().primary : this.c().cardAlt)
      .border({ width: 1, color: t.done === 1 ? this.c().primary : this.c().line })
      .alignContent(Alignment.Center)
      .onClick(() => {
        this.toggle(t);
      })

      Column({ space: 5 }) {
        Text(t.title)
          .fontSize(15)
          .fontColor(t.done === 1 ? this.c().faint : this.c().text)
          .decoration({ type: t.done === 1 ? TextDecorationType.LineThrough : TextDecorationType.None })
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })

        Row({ space: 6 }) {
          if (t.courseName.length > 0) {
            TagPill({ text: t.courseName, bg: this.c().primarySoft, fg: this.c().primary, textSize: 10 })
          }
          if (t.priority === 2 && t.done === 0) {
            TagPill({ text: '紧急', bg: '#1AD94B4B', fg: this.c().danger, textSize: 10 })
          }
          Text(formatMDHM(t.dueAt))
            .fontSize(10)
            .fontColor(this.c().faint)
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      Text(deadlineText(t.dueAt, this.nowTs))
        .fontSize(11)
        .fontColor(this.dueColor(t))
    }
    .width('100%')
    .padding(14)
    .backgroundColor(this.c().card)
    .borderRadius(RADIUS_CARD)
    .border({ width: 1, color: this.c().isDark ? '#14FFFFFF' : '#0A1B3A5C' })
    .shadow(cardShadow(this.c(), 1))
    .onClick(() => {
      EditBus.taskId = t.id;
      router.pushUrl({ url: 'pages/TaskEditPage' });
    })
    .gesture(LongPressGesture().onAction(() => {
      this.remove(t);
    }))
  }

  build() {
    Column() {
      // 头部
      Row() {
        Column({ space: 4 }) {
          Text('作业与 DDL')
            .fontSize(this.wide ? 24 : 20)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.c().text)
          Row({ space: 8 }) {
            Text('待办 ' + this.pendingCount())
              .fontSize(10)
              .fontColor(this.c().primary)
              .backgroundColor(this.c().primarySoft)
              .borderRadius(8)
              .padding({ left: 8, right: 8, top: 3, bottom: 3 })
            Text('逾期 ' + this.overdueCount())
              .fontSize(10)
              .fontColor(this.overdueCount() > 0 ? this.c().danger : this.c().faint)
              .backgroundColor(withAlpha(this.overdueCount() > 0 ? this.c().danger : this.c().faint, 0.12))
              .borderRadius(8)
              .padding({ left: 8, right: 8, top: 3, bottom: 3 })
          }
        }
        .alignItems(HorizontalAlign.Start)

        Blank()

        Row({ space: 4 }) {
          Text('＋')
            .fontSize(18)
            .fontColor(this.c().onPrimary)
          Text('新建')
            .fontSize(13)
            .fontColor(this.c().onPrimary)
        }
        .padding({ left: 14, right: 14, top: 8, bottom: 8 })
        .backgroundColor(this.c().primary)
        .borderRadius(12)
        .onClick(() => {
          EditBus.resetTask();
          router.pushUrl({ url: 'pages/TaskEditPage' });
        })
      }
      .width('100%')
      .padding({ left: this.wide ? 24 : 16, right: this.wide ? 24 : 16, top: 14, bottom: 10 })

      // 搜索
      Row({ space: 8 }) {
        Text('🔍').fontSize(13)
        TextInput({ text: this.keyword, placeholder: '搜索作业标题、课程或备注' })
          .fontSize(13)
          .fontColor(this.c().text)
          .placeholderColor(this.c().faint)
          .backgroundColor(Color.Transparent)
          .padding(0)
          .height(40)
          .layoutWeight(1)
          .onChange((v: string) => {
            this.keyword = v;
          })
        if (this.keyword.length > 0) {
          Text('✕')
            .fontSize(12)
            .fontColor(this.c().sub)
            .padding({ left: 6, right: 2, top: 6, bottom: 6 })
            .onClick(() => {
              this.keyword = '';
            })
        }
      }
      .width('100%')
      .padding({ left: 12, right: 12 })
      .backgroundColor(this.c().card)
      .borderRadius(12)
      .margin({ left: this.wide ? 24 : 16, right: this.wide ? 24 : 16, bottom: 10 })

      // 筛选
      Row({ space: 4 }) {
        ForEach(FILTERS, (f: string, i: number) => {
          Text(f)
            .fontSize(12)
            .layoutWeight(1)
            .textAlign(TextAlign.Center)
            .fontWeight(this.filter === i ? FontWeight.Medium : FontWeight.Normal)
            .fontColor(this.filter === i ? this.c().onPrimary : this.c().sub)
            .backgroundColor(this.filter === i ? this.c().primary : Color.Transparent)
            .borderRadius(9)
            .padding({ top: 8, bottom: 8 })
            .onClick(() => {
              this.filter = i;
            })
        }, (f: string) => f)
      }
      .width('100%')
      .padding(4)
      .backgroundColor(this.c().cardAlt)
      .borderRadius(13)
      .margin({ left: this.wide ? 24 : 16, right: this.wide ? 24 : 16, bottom: 12 })

      Scroll() {
        Column({ space: 10 }) {
          // 完成进度
          Column({ space: 8 }) {
            Row() {
              Text('全部作业完成进度')
                .fontSize(12)
                .fontColor(this.c().sub)
              Blank()
              Text(this.doneCount() + ' / ' + this.tasks.length + ' 已完成 · ' + this.progressPct() + '%')
                .fontSize(12)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.c().primary)
            }
            .width('100%')

            Stack({ alignContent: Alignment.Start }) {
              Row()
                .width('100%')
                .height(7)
                .backgroundColor(this.c().cardAlt)
                .borderRadius(4)
              Row()
                .width(this.progressPct() + '%')
                .height(7)
                .linearGradient({
                  angle: 90,
                  colors: [[this.c().primary, 0.0], [this.c().accent, 1.0]]
                })
                .borderRadius(4)
            }
            .width('100%')
          }
          .width('100%')
          .padding(14)
          .backgroundColor(this.c().card)
          .borderRadius(RADIUS_CARD)
          .shadow(cardShadow(this.c(), 1))

          if (this.filtered().length === 0) {
            Column() {
              EmptyBox({
                icon: this.keyword.trim().length > 0 ? '🔎' : (this.filter === 2 ? '🗂' : '🌤'),
                text: this.keyword.trim().length > 0 ? '没有找到匹配「' + this.keyword.trim() + '」的作业' :
                  (this.filter === 2 ? '还没有完成的作业' : '这里空空如也'),
                subColor: this.c().faint
              })
            }
            .width('100%')
            .backgroundColor(this.c().card)
            .borderRadius(RADIUS_CARD)
          }

          ForEach(this.filtered(), (t: TaskItem) => {
            this.TaskRow(t)
          }, (t: TaskItem) => 'task' + t.id + '_' + t.done + '_' + t.priority + '_' + t.dueAt + '_' + t.title)

          Text('长按条目可删除')
            .fontSize(10)
            .fontColor(this.c().faint)
            .margin({ top: 8, bottom: 16 })
        }
        .width('100%')
        .padding({ left: this.wide ? 24 : 16, right: this.wide ? 24 : 16, bottom: 20 })
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .align(Alignment.Top)
    }
    .width('100%')
    .height('100%')
  }
}