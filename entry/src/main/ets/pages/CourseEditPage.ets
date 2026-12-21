import { router, promptAction } from '@kit.ArkUI';
import { Course } from '../model/Models';
import { Store } from '../db/Store';
import { Palette, paletteOf, RADIUS_CARD, COURSE_COLORS } from '../common/Theme';
import { EditBus, bumpData } from '../common/EditBus';
import { weekdayCN } from '../common/DateUtil';
import { SLOT_START, SLOT_END } from '../common/Slot';

const DAYS: number[] = [1, 2, 3, 4, 5, 6, 7];
const SLOTS: number[] = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12];
const PARITIES: string[] = ['每周', '单周', '双周'];

@Entry
@Component
struct CourseEditPage {
  @StorageProp('darkMode') darkMode: boolean = false;
  @StorageProp('accent') accent: string = 'blue';

  @State courseId: number = 0;
  @State name: string = '';
  @State teacher: string = '';
  @State location: string = '';
  @State day: number = 1;
  @State startSlot: number = 1;
  @State endSlot: number = 2;
  @State weekStart: string = '1';
  @State weekEnd: string = '16';
  @State parity: number = 0;
  @State colorIndex: number = 0;
  @State note: string = '';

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
    this.courseId = EditBus.courseId;
    if (this.courseId > 0) {
      this.load();
    }
  }

  async load(): Promise<void> {
    const c: Course | undefined = await Store.courseById(this.courseId);
    if (c === undefined) {
      return;
    }
    this.name = c.name;
    this.teacher = c.teacher;
    this.location = c.location;
    this.day = c.day;
    this.startSlot = c.startSlot;
    this.endSlot = c.endSlot;
    this.weekStart = c.weekStart + '';
    this.weekEnd = c.weekEnd + '';
    this.parity = c.parity;
    this.colorIndex = c.color;
    this.note = c.note;
  }

  private async save(): Promise<void> {
    if (this.name.trim().length === 0) {
      promptAction.showToast({ message: '请填写课程名称' });
      return;
    }
    if (this.endSlot < this.startSlot) {
      promptAction.showToast({ message: '结束节次不能早于开始节次' });
      return;
    }
    const c: Course = new Course();
    c.id = this.courseId;
    c.name = this.name.trim();
    c.teacher = this.teacher.trim();
    c.location = this.location.trim();
    c.day = this.day;
    c.startSlot = this.startSlot;
    c.endSlot = this.endSlot;
    c.weekStart = Number(this.weekStart) > 0 ? Number(this.weekStart) : 1;
    c.weekEnd = Number(this.weekEnd) > 0 ? Number(this.weekEnd) : 16;
    c.parity = this.parity;
    c.color = this.colorIndex;
    c.note = this.note.trim();

    if (this.courseId > 0) {
      await Store.updateCourse(c);
    } else {
      await Store.insertCourse(c);
    }
    bumpData();
    promptAction.showToast({ message: '课程已保存' });
    router.back();
  }

  private remove(): void {
    AlertDialog.show({
      title: '删除课程',
      message: '「' + this.name + '」将从课表中移除',
      primaryButton: { value: '取消', action: () => {
      } },
      secondaryButton: {
        value: '删除',
        fontColor: this.c().danger,
        action: () => {
          Store.deleteCourse(this.courseId).then(() => {
            bumpData();
            router.back();
          });
        }
      }
    });
  }

  @Builder
  Field(label: string, value: string, hint: string, onChange: (v: string) => void, numeric: boolean) {
    Column({ space: 5 }) {
      Text(label).fontSize(11).fontColor(this.c().sub).width('100%')
      TextInput({ text: value, placeholder: hint })
        .type(numeric ? InputType.Number : InputType.Normal)
        .fontSize(14)
        .fontColor(this.c().text)
        .placeholderColor(this.c().faint)
        .backgroundColor(this.c().cardAlt)
        .borderRadius(9)
        .height(42)
        .padding({ left: 12, right: 12 })
        .onChange((v: string) => {
          onChange(v);
        })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  Label(text: string) {
    Text(text).fontSize(11).fontColor(this.c().sub).width('100%')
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
        Text(this.courseId > 0 ? '编辑课程' : '添加课程')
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
            this.Field('课程名称', this.name, '如：操作系统', (v: string) => {
              this.name = v;
            }, false)
            Row({ space: 10 }) {
              Column() {
                this.Field('任课教师', this.teacher, '如：张明', (v: string) => {
                  this.teacher = v;
                }, false)
              }.layoutWeight(1)
              Column() {
                this.Field('上课地点', this.location, '如：A301', (v: string) => {
                  this.location = v;
                }, false)
              }.layoutWeight(1)
            }.width('100%')
          }
          .width('100%')
          .padding(14)
          .backgroundColor(this.c().card)
          .borderRadius(RADIUS_CARD)

          // 星期
          Column({ space: 8 }) {
            this.Label('上课星期')
            Row({ space: 5 }) {
              ForEach(DAYS, (d: number) => {
                Text(weekdayCN(d).substring(1))
                  .fontSize(12)
                  .layoutWeight(1)
                  .textAlign(TextAlign.Center)
                  .padding({ top: 8, bottom: 8 })
                  .fontColor(this.day === d ? this.c().onPrimary : this.c().sub)
                  .backgroundColor(this.day === d ? this.c().primary : this.c().cardAlt)
                  .borderRadius(8)
                  .onClick(() => {
                    this.day = d;
                  })
              }, (d: number) => 'd' + d)
            }.width('100%')
          }
          .width('100%')
          .padding(14)
          .backgroundColor(this.c().card)
          .borderRadius(RADIUS_CARD)
          .alignItems(HorizontalAlign.Start)

          // 节次
          Column({ space: 10 }) {
            Row() {
              Text('开始节次').fontSize(11).fontColor(this.c().sub)
              Blank()
              Text(SLOT_START[this.startSlot - 1]).fontSize(11).fontColor(this.c().primary)
            }.width('100%')
            Row({ space: 4 }) {
              ForEach(SLOTS, (s: number) => {
                Text(s + '')
                  .fontSize(11)
                  .layoutWeight(1)
                  .textAlign(TextAlign.Center)
                  .padding({ top: 6, bottom: 6 })
                  .fontColor(this.startSlot === s ? this.c().onPrimary : this.c().sub)
                  .backgroundColor(this.startSlot === s ? this.c().primary : this.c().cardAlt)
                  .borderRadius(6)
                  .onClick(() => {
                    this.startSlot = s;
                    if (this.endSlot < s) {
                      this.endSlot = s;
                    }
                  })
              }, (s: number) => 'ss' + s)
            }.width('100%')

            Row() {
              Text('结束节次').fontSize(11).fontColor(this.c().sub)
              Blank()
              Text(SLOT_END[this.endSlot - 1]).fontSize(11).fontColor(this.c().primary)
            }.width('100%')
            Row({ space: 4 }) {
              ForEach(SLOTS, (s: number) => {
                Text(s + '')
                  .fontSize(11)
                  .layoutWeight(1)
                  .textAlign(TextAlign.Center)
                  .padding({ top: 6, bottom: 6 })
                  .fontColor(this.endSlot === s ? this.c().onPrimary : this.c().sub)
                  .backgroundColor(this.endSlot === s ? this.c().primary : this.c().cardAlt)
                  .borderRadius(6)
                  .onClick(() => {
                    this.endSlot = s;
                    if (s < this.startSlot) {
                      this.startSlot = s;
                    }
                  })
              }, (s: number) => 'es' + s)
            }.width('100%')
          }
          .width('100%')
          .padding(14)
          .backgroundColor(this.c().card)
          .borderRadius(RADIUS_CARD)
          .alignItems(HorizontalAlign.Start)

          // 周次与单双周
          Column({ space: 10 }) {
            Row({ space: 10 }) {
              Column() {
                this.Field('起始周', this.weekStart, '1', (v: string) => {
                  this.weekStart = v;
                }, true)
              }.layoutWeight(1)
              Column() {
                this.Field('结束周', this.weekEnd, '16', (v: string) => {
                  this.weekEnd = v;
                }, true)
              }.layoutWeight(1)
            }.width('100%')

            this.Label('单双周')
            Row({ space: 8 }) {
              ForEach(PARITIES, (p: string, i: number) => {
                Text(p)
                  .fontSize(12)
                  .fontColor(this.parity === i ? this.c().onPrimary : this.c().sub)
                  .backgroundColor(this.parity === i ? this.c().primary : this.c().cardAlt)
                  .padding({ left: 14, right: 14, top: 6, bottom: 6 })
                  .borderRadius(8)
                  .onClick(() => {
                    this.parity = i;
                  })
              }, (p: string) => p)
            }.width('100%')
          }
          .width('100%')
          .padding(14)
          .backgroundColor(this.c().card)
          .borderRadius(RADIUS_CARD)
          .alignItems(HorizontalAlign.Start)

          // 颜色
          Column({ space: 10 }) {
            this.Label('课程颜色')
            Row({ space: 10 }) {
              ForEach(COURSE_COLORS, (col: string, i: number) => {
                Stack() {
                  if (this.colorIndex === i) {
                    Text('✓').fontSize(12).fontColor('#FFFFFF')
                  }
                }
                .width(28)
                .height(28)
                .borderRadius(14)
                .backgroundColor(col)
                .alignContent(Alignment.Center)
                .onClick(() => {
                  this.colorIndex = i;
                })
              }, (col: string) => 'col' + col)
            }.width('100%')
          }
          .width('100%')
          .padding(14)
          .backgroundColor(this.c().card)
          .borderRadius(RADIUS_CARD)
          .alignItems(HorizontalAlign.Start)

          if (this.courseId > 0) {
            Text('删除这门课')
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