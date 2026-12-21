import { router } from '@kit.ArkUI';
import { Course } from '../model/Models';
import { Store } from '../db/Store';
import { Palette, paletteOf, RADIUS_CARD, courseColor, withAlpha, cardShadow } from '../common/Theme';
import { SectionTitle, EmptyBox, TagPill } from '../component/Common';
import { dayOfWeek, weekdayCN, formatDateCN, termWeek, startOfDay } from '../common/DateUtil';
import { SLOT_START, SLOT_END, SLOT_COUNT, slotRange } from '../common/Slot';
import { EditBus } from '../common/EditBus';

const DAYS: number[] = [1, 2, 3, 4, 5, 6, 7];
const SLOTS: number[] = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12];
const SLOT_H: number = 56;

@Component
export struct ScheduleView {
  @Prop wide: boolean = false;
  @StorageProp('darkMode') darkMode: boolean = false;
  @StorageProp('accent') accent: string = 'blue';
  @StorageProp('dataVersion') @Watch('onData') dataVersion: number = 0;
  @StorageProp('termStart') termStart: number = 0;

  @State courses: Course[] = [];
  @State selectedDay: number = 1;
  /** 相对当前教学周的偏移：0 本周，-1 上周，+1 下周 */
  @State weekOffset: number = 0;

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
    this.courses = await Store.courses();
    this.syncSelectedDay();
  }

  /** 开学时间（兜底：万一 AppStorage 里没取到，就用 2026-09-01） */
  private startTs(): number {
    return this.termStart > 0 ? this.termStart : new Date(2026, 8, 1).getTime();
  }

  /** 相对本周偏移 offset 的教学周（不小于 1） */
  private weekOfOffset(offset: number): number {
    const w: number = termWeek(this.startTs(), Date.now()) + offset;
    return w < 1 ? 1 : w;
  }

  private curWeek(): number {
    return this.weekOfOffset(this.weekOffset);
  }

  /** 切换到相对本周偏移 offset 的周；早于第 1 周则不动 */
  private stepWeek(delta: number): void {
    const nextOffset: number = this.weekOffset + delta;
    const rawWeek: number = termWeek(this.startTs(), Date.now()) + nextOffset;
    if (rawWeek < 1) {
      return;
    }
    this.weekOffset = nextOffset;
    this.syncSelectedDay();
  }

  /** 回到本周 */
  private backToThisWeek(): void {
    this.weekOffset = 0;
    this.syncSelectedDay();
  }

  /** 某教学周有课的日子（1-7，升序） */
  private daysWithCourses(week: number): number[] {
    const days: number[] = [];
    for (let d = 1; d <= 7; d++) {
      if (this.coursesOfWeek(d, week).length > 0) {
        days.push(d);
      }
    }
    return days;
  }

  /**
   * 默认展示哪一天：
   * anchor 有课就选 anchor；否则选这周 anchor 之后最近的有课日；
   * 再不行就选这周第一个有课日；整周没课返回周一
   */
  private pickDay(week: number, anchor: number): number {
    const days: number[] = this.daysWithCourses(week);
    if (days.length === 0) {
      return 1;
    }
    if (days.indexOf(anchor) >= 0) {
      return anchor;
    }
    for (let i = 0; i < days.length; i++) {
      if (days[i] > anchor) {
        return days[i];
      }
    }
    return days[0];
  }

  /**
   * 校准选中日：
   * - 看本周时以「今天」为基准，周末/当天没课会自动落到下一个有课的日子（例如周一）
   * - 翻看其他周时以当前选中日为基准
   */
  private syncSelectedDay(): void {
    const week: number = this.curWeek();
    const anchor: number = this.weekOffset === 0 ? dayOfWeek(Date.now()) : this.selectedDay;
    this.selectedDay = this.pickDay(week, anchor);
  }

  private isToday(d: number): boolean {
    return this.weekOffset === 0 && d === dayOfWeek(Date.now());
  }

  /** 某一教学周周一的日期（以开学所在周为第 1 周） */
  private weekMonday(week: number): Date {
    const d: Date = new Date(startOfDay(this.startTs()));
    const wd: number = d.getDay() === 0 ? 7 : d.getDay();
    d.setDate(d.getDate() - (wd - 1) + (week - 1) * 7);
    return d;
  }

  /** 第 curWeek 周、星期 day 的日期文字：M/D */
  private dayLabel(d: number): string {
    const dt: Date = this.weekMonday(this.curWeek());
    dt.setDate(dt.getDate() + (d - 1));
    return (dt.getMonth() + 1) + '/' + dt.getDate();
  }

  /** 课程在第 week 周是否要上（起止周 + 单双周） */
  private inWeek(c: Course, week: number): boolean {
    if (week < c.weekStart || week > c.weekEnd) {
      return false;
    }
    if (c.parity === 1) {
      return week % 2 === 1;
    }
    if (c.parity === 2) {
      return week % 2 === 0;
    }
    return true;
  }

  private coursesOfWeek(day: number, week: number): Course[] {
    const list: Course[] = [];
    for (let i = 0; i < this.courses.length; i++) {
      const c: Course = this.courses[i];
      if (c.day === day && this.inWeek(c, week)) {
        list.push(c);
      }
    }
    return list;
  }

  private coursesOf(day: number): Course[] {
    return this.coursesOfWeek(day, this.curWeek());
  }

  /** 不同的课程门数（同一门课按周次拆成多条时只算一门） */
  private courseCount(): number {
    const names: string[] = [];
    for (let i = 0; i < this.courses.length; i++) {
      if (names.indexOf(this.courses[i].name) < 0) {
        names.push(this.courses[i].name);
      }
    }
    return names.length;
  }

  /** 所有课程里最晚的结束周 */
  private maxWeek(): number {
    let m: number = 0;
    for (let i = 0; i < this.courses.length; i++) {
      if (this.courses[i].weekEnd > m) {
        m = this.courses[i].weekEnd;
      }
    }
    return m;
  }

  /** 当前这一周是不是完全没课 */
  private weekEmpty(): boolean {
    return this.daysWithCourses(this.curWeek()).length === 0;
  }

  /** 当前周里，除选中日之外最近的有课日；没有则返回 0 */
  private altDay(): number {
    const days: number[] = this.daysWithCourses(this.curWeek());
    for (let i = 0; i < days.length; i++) {
      if (days[i] > this.selectedDay) {
        return days[i];
      }
    }
    for (let i = days.length - 1; i >= 0; i--) {
      if (days[i] < this.selectedDay) {
        return days[i];
      }
    }
    return 0;
  }

  private altDayText(): string {
    const d: number = this.altDay();
    const n: number = this.coursesOfWeek(d, this.curWeek()).length;
    return '看看' + weekdayCN(d) + ' ' + this.dayLabel(d) + ' · ' + n + ' 门课 ›';
  }

  /** 当天没课时的提示文案 */
  private emptyDayTitle(): string {
    const wd: string = weekdayCN(this.selectedDay);
    if (this.weekEmpty()) {
      if (this.courses.length === 0) {
        return '还没有课程，点右上角「＋ 添加」';
      }
      return '第 ' + this.curWeek() + ' 周没有排课（课程排到第 ' + this.maxWeek() + ' 周）';
    }
    if (this.weekOffset === 0 && this.selectedDay === dayOfWeek(Date.now())) {
      return '今天（' + wd + '）没有课';
    }
    if (this.weekOffset === 0) {
      return wd + '没有课';
    }
    return '第 ' + this.curWeek() + ' 周' + wd + '没有课';
  }

  private openCourse(c: Course): void {
    EditBus.courseId = c.id;
    router.pushUrl({ url: 'pages/CourseEditPage' });
  }

  private addCourse(): void {
    EditBus.resetCourse();
    router.pushUrl({ url: 'pages/CourseEditPage' });
  }

  private parityText(p: number): string {
    if (p === 1) {
      return '单周';
    }
    if (p === 2) {
      return '双周';
    }
    return '';
  }

  // ---------- 桌面端：整周课表 ----------

  @Builder
  WeekGrid() {
    Column() {
      // 表头
      Row() {
        Column().width(42)
        ForEach(DAYS, (d: number) => {
          Column({ space: 3 }) {
            Text(weekdayCN(d))
              .fontSize(12)
              .fontWeight(this.isToday(d) ? FontWeight.Bold : FontWeight.Normal)
              .fontColor(this.isToday(d) ? this.c().primary : this.c().sub)
            Text(this.dayLabel(d))
              .fontSize(9)
              .fontColor(this.c().faint)
          }
          .layoutWeight(1)
          .height(38)
          .justifyContent(FlexAlign.Center)
        }, (d: number) => 'h' + d + '_' + this.weekOffset)
      }
      .width('100%')

      Divider().color(this.c().line).strokeWidth(0.5)

      if (this.weekEmpty()) {
        Text(this.emptyDayTitle())
          .fontSize(12)
          .fontColor(this.c().sub)
          .width('100%')
          .textAlign(TextAlign.Center)
          .padding({ top: 14, bottom: 2 })
      }

      // 网格主体
      Row() {
        Column() {
          ForEach(SLOTS, (s: number) => {
            Column({ space: 1 }) {
              Text(SLOT_START[s - 1])
                .fontSize(9)
                .fontColor(this.c().faint)
              Text(SLOT_END[s - 1])
                .fontSize(8)
                .fontColor(this.c().line)
            }
            .width('100%')
            .height(SLOT_H)
            .justifyContent(FlexAlign.Start)
          }, (s: number) => 't' + s)
        }
        .width(42)

        ForEach(DAYS, (d: number) => {
          Stack({ alignContent: Alignment.TopStart }) {
            // 背景格线
            Column() {
              ForEach(SLOTS, (s: number) => {
                Column()
                  .width('100%')
                  .height(SLOT_H)
                  .border({ width: { bottom: 0.5 }, color: this.c().line })
              }, (s: number) => 'g' + d + '_' + s)
            }
            .width('100%')
            .height(SLOT_H * SLOT_COUNT)

            // 今天高亮
            if (this.isToday(d)) {
              Column()
                .width('100%')
                .height(SLOT_H * SLOT_COUNT)
                .backgroundColor(this.c().primarySoft)
                .opacity(0.45)
            }

            // 课程块
            ForEach(this.coursesOf(d), (item: Course) => {
              Column({ space: 3 }) {
                Text(item.name)
                  .fontSize(11)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(courseColor(item.color))
                  .maxLines(2)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                Text(item.location)
                  .fontSize(9)
                  .fontColor(this.c().sub)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                if (this.parityText(item.parity).length > 0) {
                  Text(this.parityText(item.parity))
                    .fontSize(8)
                    .fontColor(this.c().sub)
                }
              }
              .alignItems(HorizontalAlign.Start)
              .width('100%')
              .padding({ left: 5, right: 3, top: 4, bottom: 4 })
              .height((item.endSlot - item.startSlot + 1) * SLOT_H - 4)
              .backgroundColor(withAlpha(courseColor(item.color), 0.13))
              .borderRadius(9)
              .border({ width: 1, color: withAlpha(courseColor(item.color), 0.28) })
              .position({ x: 2, y: (item.startSlot - 1) * SLOT_H + 2 })
              .onClick(() => {
                this.openCourse(item);
              })
            }, (item: Course) => 'c' + item.id + '_' + this.weekOffset + '_' + item.startSlot)
          }
          .layoutWeight(1)
          .height(SLOT_H * SLOT_COUNT)
        }, (d: number) => 'd' + d)
      }
      .width('100%')
      .alignItems(VerticalAlign.Top)
    }
    .width('100%')
    .padding({ left: 8, right: 8, bottom: 8 })
    .backgroundColor(this.c().card)
    .borderRadius(RADIUS_CARD)
    .shadow(cardShadow(this.c(), 1))
  }

  // ---------- 手机端：单日列表 ----------

  @Builder
  DayBar() {
    Row({ space: 6 }) {
      ForEach(DAYS, (d: number) => {
        Column({ space: 2 }) {
          Text(weekdayCN(d).substring(1))
            .fontSize(13)
            .fontWeight(this.selectedDay === d ? FontWeight.Bold : FontWeight.Normal)
            .fontColor(this.selectedDay === d ? this.c().onPrimary : (this.isToday(d) ? this.c().primary : this.c().sub))
          Text(this.dayLabel(d))
            .fontSize(9)
            .fontColor(this.selectedDay === d ? this.c().onPrimary : this.c().faint)
          // 有课的日子下面亮一个小圆点
          Column()
            .width(5)
            .height(5)
            .borderRadius(2.5)
            .backgroundColor(this.selectedDay === d ? this.c().onPrimary : this.c().primary)
            .opacity(this.coursesOf(d).length > 0 ? 1 : 0)
        }
        .layoutWeight(1)
        .height(54)
        .justifyContent(FlexAlign.Center)
        .backgroundColor(this.selectedDay === d ? this.c().primary : this.c().card)
        .borderRadius(12)
        .border({ width: this.isToday(d) && this.selectedDay !== d ? 1 : 0, color: this.c().primary })
        .onClick(() => {
          this.selectedDay = d;
        })
      }, (d: number) => 'day' + d + '_' + this.curWeek() + '_' + this.coursesOf(d).length)
    }
    .width('100%')
  }

  @Builder
  DayList() {
    Column({ space: 10 }) {
      ForEach(this.coursesOf(this.selectedDay), (item: Course) => {
        Row({ space: 12 }) {
          Column({ space: 2 }) {
            Text(SLOT_START[item.startSlot - 1])
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor(courseColor(item.color))
            Text(SLOT_END[item.endSlot - 1])
              .fontSize(10)
              .fontColor(this.c().faint)
          }
          .width(44)
          .alignItems(HorizontalAlign.Start)

          Column()
            .width(4)
            .height(42)
            .backgroundColor(courseColor(item.color))
            .borderRadius(2)

          Column({ space: 4 }) {
            Row({ space: 6 }) {
              Text(item.name)
                .fontSize(15)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.c().text)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
              if (this.parityText(item.parity).length > 0) {
                TagPill({
                  text: this.parityText(item.parity),
                  bg: this.c().cardAlt,
                  fg: this.c().sub
                })
              }
            }
            Text(slotRange(item.startSlot, item.endSlot) + ' · ' + item.location + (item.teacher.length > 0 ? ' · ' + item.teacher : ''))
              .fontSize(11)
              .fontColor(this.c().sub)
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)
        }
        .width('100%')
        .padding(14)
        .backgroundColor(this.c().card)
        .borderRadius(RADIUS_CARD)
        .shadow(cardShadow(this.c(), 1))
        .onClick(() => {
          this.openCourse(item);
        })
      }, (item: Course) => 'dc' + item.id + '_' + this.weekOffset)

      if (this.coursesOf(this.selectedDay).length === 0) {
        Column({ space: 2 }) {
          EmptyBox({
            icon: this.weekEmpty() ? '📭' : '🌤',
            text: this.emptyDayTitle(),
            subColor: this.c().faint
          })
          if (this.altDay() > 0) {
            Text(this.altDayText())
              .fontSize(12)
              .fontColor(this.c().primary)
              .backgroundColor(this.c().primarySoft)
              .borderRadius(10)
              .padding({ left: 14, right: 14, top: 7, bottom: 7 })
              .margin({ top: -14, bottom: 20 })
              .onClick(() => {
                this.selectedDay = this.altDay();
              })
          }
        }
        .width('100%')
        .backgroundColor(this.c().card)
        .borderRadius(RADIUS_CARD)
      }
    }
    .width('100%')
  }

  build() {
    Column() {
      // 头部
      Row() {
        Column({ space: 6 }) {
          Text('我的课表')
            .fontSize(this.wide ? 24 : 20)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.c().text)
          Row({ space: 6 }) {
            Text('‹')
              .fontSize(15)
              .fontColor(this.curWeek() > 1 ? this.c().sub : this.c().faint)
              .padding({ left: 9, right: 9, top: 2, bottom: 4 })
              .backgroundColor(this.c().card)
              .borderRadius(8)
              .onClick(() => {
                this.stepWeek(-1);
              })
            Text('第 ' + this.curWeek() + ' 周')
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.c().primary)
              .width(52)
              .textAlign(TextAlign.Center)
            Text('›')
              .fontSize(15)
              .fontColor(this.c().sub)
              .padding({ left: 9, right: 9, top: 2, bottom: 4 })
              .backgroundColor(this.c().card)
              .borderRadius(8)
              .onClick(() => {
                this.stepWeek(1);
              })
            if (this.weekOffset !== 0) {
              Text('回到本周')
                .fontSize(11)
                .fontColor(this.c().primary)
                .backgroundColor(this.c().primarySoft)
                .borderRadius(7)
                .padding({ left: 8, right: 8, top: 4, bottom: 4 })
                .margin({ left: 2 })
                .onClick(() => {
                  this.backToThisWeek();
                })
            } else {
              Text('共 ' + this.courseCount() + ' 门课')
                .fontSize(11)
                .fontColor(this.c().sub)
                .margin({ left: 2 })
            }
          }
          .alignItems(VerticalAlign.Center)
        }
        .alignItems(HorizontalAlign.Start)

        Blank()

        Row({ space: 4 }) {
          Text('＋')
            .fontSize(18)
            .fontColor(this.c().onPrimary)
          Text('添加')
            .fontSize(13)
            .fontColor(this.c().onPrimary)
        }
        .padding({ left: 14, right: 14, top: 8, bottom: 8 })
        .backgroundColor(this.c().primary)
        .borderRadius(12)
        .onClick(() => {
          this.addCourse();
        })
      }
      .width('100%')
      .padding({ left: this.wide ? 24 : 16, right: this.wide ? 24 : 16, top: 14, bottom: 12 })

      if (this.wide) {
        Scroll() {
          this.WeekGrid()
        }
        .layoutWeight(1)
        .scrollBar(BarState.Off)
        .align(Alignment.Top)
        .padding({ left: 16, right: 16, bottom: 12 })
      } else {
        Column({ space: 12 }) {
          this.DayBar()
          Scroll() {
            this.DayList()
          }
          .layoutWeight(1)
          .scrollBar(BarState.Off)
          .align(Alignment.Top)
        }
        .layoutWeight(1)
        .padding({ left: 16, right: 16, bottom: 12 })
      }
    }
    .width('100%')
    .height('100%')
  }
}