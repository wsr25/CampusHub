import { router } from '@kit.ArkUI';
import { Course, TaskItem } from '../model/Models';
import { Notice, NOTICES } from '../model/Notices';
import { Exam, sortedExams } from '../model/Exams';
import { Store } from '../db/Store';
import { Pref } from '../db/Pref';
import { Palette, paletteOf, RADIUS_CARD, heroColors, withAlpha, cardShadow, courseColor } from '../common/Theme';
import { SectionTitle, EmptyBox, TagPill } from '../component/Common';
import { dayOfWeek, formatDateCN, weekdayCN, deadlineText, termWeek, formatMDHM, startOfDay, pad2 } from '../common/DateUtil';
import { slotRange, currentSlot } from '../common/Slot';
import { EditBus } from '../common/EditBus';

@Component
export struct HomeView {
  @Prop wide: boolean = false;
  @Prop userName: string = '同学';
  @StorageProp('darkMode') darkMode: boolean = false;
  @StorageProp('accent') accent: string = 'blue';
  @StorageProp('dataVersion') @Watch('onData') dataVersion: number = 0;
  @StorageProp('termStart') termStart: number = 0;

  @State courses: Course[] = [];
  @State tasks: TaskItem[] = [];
  @State readIds: number[] = [];
  @State nowTs: number = Date.now();

  onNavigate: (index: number) => void = () => {
  };

  private timer: number = -1;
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

  private hc(): string[] {
    return heroColors(this.darkMode, this.accent);
  }

  aboutToAppear(): void {
    this.load();
    this.loadRead();
    this.timer = setInterval(() => {
      this.nowTs = Date.now();
    }, 60000);
  }

  async loadRead(): Promise<void> {
    const raw: string = await Pref.getString('noticeRead', '');
    if (raw.length === 0) {
      return;
    }
    const parts: string[] = raw.split(',');
    const ids: number[] = [];
    for (let i = 0; i < parts.length; i++) {
      const n: number = Number(parts[i]);
      if (n > 0 && ids.indexOf(n) < 0) {
        ids.push(n);
      }
    }
    this.readIds = ids;
  }

  private isRead(id: number): boolean {
    return this.readIds.indexOf(id) >= 0;
  }

  private unreadCount(): number {
    let n: number = 0;
    for (let i = 0; i < NOTICES.length; i++) {
      if (!this.isRead(NOTICES[i].id)) {
        n++;
      }
    }
    return n;
  }

  private async markRead(id: number): Promise<void> {
    if (this.readIds.indexOf(id) >= 0) {
      return;
    }
    const next: number[] = this.readIds.slice();
    next.push(id);
    this.readIds = next;
    await Pref.putString('noticeRead', next.join(','));
  }

  private async markAllRead(): Promise<void> {
    if (this.unreadCount() === 0) {
      return;
    }
    const ids: number[] = [];
    for (let i = 0; i < NOTICES.length; i++) {
      ids.push(NOTICES[i].id);
    }
    this.readIds = ids;
    await Pref.putString('noticeRead', ids.join(','));
  }

  private openNotice(n: Notice): void {
    this.markRead(n.id);
    AlertDialog.show({
      title: n.tag + ' · ' + n.source + ' · ' + n.date,
      message: n.title + '\n\n' + n.body,
      confirm: {
        value: '知道了',
        action: () => {
        }
      }
    });
  }

  /** 未读优先，首页最多展示 5 条 */
  private homeNotices(): Notice[] {
    const out: Notice[] = [];
    for (let i = 0; i < NOTICES.length; i++) {
      if (!this.isRead(NOTICES[i].id)) {
        out.push(NOTICES[i]);
      }
    }
    for (let i = 0; i < NOTICES.length; i++) {
      if (this.isRead(NOTICES[i].id)) {
        out.push(NOTICES[i]);
      }
    }
    return out.slice(0, 5);
  }

  private tagFg(tag: string): string {
    if (tag === '教务') {
      return this.c().primary;
    }
    if (tag === '讲座') {
      return this.c().accent;
    }
    if (tag === '图书馆' || tag === '体育') {
      return this.c().success;
    }
    if (tag === '学工') {
      return this.c().warn;
    }
    return this.c().primary;
  }

  // ---------- 考试安排 ----------

  private exams(): Exam[] {
    return sortedExams();
  }

  private isExamPast(e: Exam): boolean {
    return this.nowTs > e.endAt;
  }

  private examDays(e: Exam): number {
    return Math.round((startOfDay(e.startAt) - startOfDay(this.nowTs)) / 86400000);
  }

  private examBadge(e: Exam): string {
    if (this.nowTs > e.endAt) {
      return '已结束';
    }
    if (this.nowTs >= e.startAt) {
      return '考试中';
    }
    const d: number = this.examDays(e);
    if (d <= 0) {
      return '今天';
    }
    if (d === 1) {
      return '明天';
    }
    return '还有 ' + d + ' 天';
  }

  private examUrgent(e: Exam): boolean {
    return !this.isExamPast(e) && (this.nowTs >= e.startAt || this.examDays(e) <= 3);
  }

  private examBadgeFg(e: Exam): string {
    if (this.isExamPast(e)) {
      return this.c().faint;
    }
    return this.examUrgent(e) ? this.c().danger : this.c().primary;
  }

  private examBadgeBg(e: Exam): string {
    if (this.isExamPast(e)) {
      return this.c().cardAlt;
    }
    return this.examUrgent(e) ? withAlpha(this.c().danger, 0.12) : this.c().primarySoft;
  }

  private examTimeLabel(e: Exam): string {
    const s: Date = new Date(e.startAt);
    const t: Date = new Date(e.endAt);
    return pad2(s.getHours()) + ':' + pad2(s.getMinutes()) + '-' + pad2(t.getHours()) + ':' + pad2(t.getMinutes());
  }

  private nextExam(): Exam | undefined {
    const list: Exam[] = this.exams();
    for (let i = 0; i < list.length; i++) {
      if (this.nowTs <= list[i].endAt) {
        return list[i];
      }
    }
    return undefined;
  }

  private nextExamTip(): string {
    const nx: Exam | undefined = this.nextExam();
    if (nx === undefined) {
      return '全部已结束';
    }
    if (this.nowTs >= nx.startAt) {
      return '正在考试：' + nx.course;
    }
    const d: number = this.examDays(nx);
    return d <= 0 ? '下一场：今天 ' + nx.course : '下一场：' + d + ' 天后 · ' + nx.course;
  }

  private openNextExam(): void {
    const nx: Exam | undefined = this.nextExam();
    if (nx !== undefined) {
      this.openExam(nx);
    }
  }

  private openExam(e: Exam): void {
    AlertDialog.show({
      title: e.course + ' · ' + e.method,
      message: '课程代码：' + e.code + '（选课课号 ' + e.courseNo + '）\n' +
        '学分：' + e.credit + '　教师：' + e.teacher + '\n' +
        '考试时间：' + (new Date(e.startAt).getMonth() + 1) + '月' + new Date(e.startAt).getDate() + '日 ' +
        weekdayCN(dayOfWeek(e.startAt)) + ' ' + this.examTimeLabel(e) + '（第' + e.startSlot + '-' + e.endSlot + '节）\n' +
        '考场：' + (e.room.length > 0 ? e.room : '待教务公布') + '\n' +
        '倒计时：' + this.examBadge(e),
      confirm: {
        value: '知道了',
        action: () => {
        }
      }
    });
  }

  /** 当前是第几教学周 */
  private curWeek(): number {
    return termWeek(this.termStart, this.nowTs);
  }

  /** 课程在第 week 周是否要上（考虑起止周与单双周） */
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

  aboutToDisappear(): void {
    if (this.timer >= 0) {
      clearInterval(this.timer);
      this.timer = -1;
    }
  }

  onData(): void {
    this.load();
  }

  async load(): Promise<void> {
    this.courses = await Store.courses();
    this.tasks = await Store.tasks();
    this.nowTs = Date.now();
  }

  private greeting(): string {
    const h: number = new Date(this.nowTs).getHours();
    if (h < 6) {
      return '夜深了';
    }
    if (h < 9) {
      return '早上好';
    }
    if (h < 12) {
      return '上午好';
    }
    if (h < 14) {
      return '中午好';
    }
    if (h < 18) {
      return '下午好';
    }
    return '晚上好';
  }

  private todayCourses(): Course[] {
    const d: number = dayOfWeek(this.nowTs);
    const week: number = this.curWeek();
    const list: Course[] = [];
    for (let i = 0; i < this.courses.length; i++) {
      const c: Course = this.courses[i];
      if (c.day === d && this.inWeek(c, week)) {
        list.push(c);
      }
    }
    return list;
  }

  /** 接下来 7 天里最早有课的一天距今天几天（1-7）；都没有课返回 0 */
  private nextClassOffset(): number {
    const today: number = dayOfWeek(this.nowTs);
    const base: number = this.curWeek();
    for (let k = 1; k <= 7; k++) {
      const idx: number = today - 1 + k;
      const d: number = idx % 7 + 1;
      const w: number = base + Math.floor(idx / 7);
      for (let i = 0; i < this.courses.length; i++) {
        const c: Course = this.courses[i];
        if (c.day === d && this.inWeek(c, w)) {
          return k;
        }
      }
    }
    return 0;
  }

  /** 今天没课时，预告下一次上课是哪天、有几节课 */
  private nextClassText(): string {
    const k: number = this.nextClassOffset();
    if (k <= 0) {
      return '';
    }
    const idx: number = dayOfWeek(this.nowTs) - 1 + k;
    const d: number = idx % 7 + 1;
    const w: number = this.curWeek() + Math.floor(idx / 7);
    let n: number = 0;
    for (let i = 0; i < this.courses.length; i++) {
      const c: Course = this.courses[i];
      if (c.day === d && this.inWeek(c, w)) {
        n++;
      }
    }
    const dt: Date = new Date(startOfDay(this.nowTs) + k * 86400000);
    const prefix: string = k === 1 ? '明天（' + weekdayCN(d) + '）' : weekdayCN(d) + '（' + (dt.getMonth() + 1) + '/' + dt.getDate() + '）';
    return prefix + '有 ' + n + ' 节课，去课表看看 ›';
  }

  private pendingTasks(): TaskItem[] {
    const list: TaskItem[] = [];
    for (let i = 0; i < this.tasks.length; i++) {
      if (this.tasks[i].done === 0) {
        list.push(this.tasks[i]);
      }
    }
    return list;
  }

  private overdueCount(): number {
    let n: number = 0;
    const pend: TaskItem[] = this.pendingTasks();
    for (let i = 0; i < pend.length; i++) {
      if (pend[i].dueAt < this.nowTs) {
        n++;
      }
    }
    return n;
  }

  private deadlineColor(due: number, p: Palette): string {
    if (due < this.nowTs) {
      return p.danger;
    }
    if (due - this.nowTs < 86400000) {
      return p.warn;
    }
    return p.sub;
  }

  @Builder
  HeroMetric(value: string, label: string) {
    Column({ space: 3 }) {
      Text(value)
        .fontSize(22)
        .fontWeight(FontWeight.Bold)
        .fontColor('#FFFFFF')
      Text(label)
        .fontSize(10)
        .fontColor(withAlpha('#FFFFFF', 0.78))
    }
    .layoutWeight(1)
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  QuickAction(icon: string, label: string, tone: string, onTap: () => void) {
    Column({ space: 8 }) {
      Stack() {
        Text(icon).fontSize(19)
      }
      .width(42)
      .height(42)
      .backgroundColor(tone)
      .borderRadius(14)
      .border({ width: 1, color: this.c().isDark ? '#14FFFFFF' : '#0F1B3A5C' })
      .alignContent(Alignment.Center)

      Text(label)
        .fontSize(11)
        .fontColor(this.c().sub)
        .maxLines(1)
    }
    .layoutWeight(1)
    .onClick(() => {
      onTap();
    })
  }

  build() {
    Scroll() {
      Column({ space: 14 }) {
        // 顶部主卡
        Column({ space: 14 }) {
          Row() {
            Column({ space: 7 }) {
              Row({ space: 6 }) {
                Text('第 ' + termWeek(this.termStart, this.nowTs) + ' 周')
                  .fontSize(9)
                  .fontColor('#FFFFFF')
                  .backgroundColor(withAlpha('#FFFFFF', 0.2))
                  .borderRadius(6)
                  .padding({ left: 7, right: 7, top: 2, bottom: 2 })
                Text(formatDateCN(this.nowTs) + ' · ' + weekdayCN(dayOfWeek(this.nowTs)))
                  .fontSize(10)
                  .fontColor(withAlpha('#FFFFFF', 0.8))
              }

              Text(this.greeting() + '，' + this.userName)
                .fontSize(this.wide ? 27 : 23)
                .fontWeight(FontWeight.Bold)
                .fontColor('#FFFFFF')

              Text(this.todayCourses().length === 0 ? '今天没课，去图书馆坐坐？' :
                ('今天 ' + this.todayCourses().length + ' 节课，' + this.pendingTasks().length + ' 个作业等着你'))
                .fontSize(11)
                .fontColor(withAlpha('#FFFFFF', 0.82))
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)

            Stack() {
              Text('🎓').fontSize(24)
            }
            .width(50)
            .height(50)
            .borderRadius(17)
            .backgroundColor(withAlpha('#FFFFFF', 0.18))
            .alignContent(Alignment.Center)
          }
          .width('100%')
          .alignItems(VerticalAlign.Top)

          Row() {
            this.HeroMetric(this.todayCourses().length + '', '今日课程')
            Column().width(0.5).height(26).backgroundColor(withAlpha('#FFFFFF', 0.25))
            this.HeroMetric(this.pendingTasks().length + '', '待办')
            Column().width(0.5).height(26).backgroundColor(withAlpha('#FFFFFF', 0.25))
            this.HeroMetric(this.overdueCount() + '', '逾期')
          }
          .width('100%')
          .padding({ top: 12, bottom: 12 })
          .backgroundColor(withAlpha('#FFFFFF', 0.13))
          .borderRadius(14)
        }
        .width('100%')
        .padding(20)
        .linearGradient({
          angle: 135,
          colors: [[this.hc()[0], 0.0], [this.hc()[1], 1.0]]
        })
        .borderRadius(24)
        .shadow(cardShadow(this.c(), 2))

        // 今日课程
        SectionTitle({
          title: '今日课程',
          action: '查看课表',
          mainColor: this.c().text,
          subColor: this.c().sub,
          onAction: () => {
            this.onNavigate(1);
          }
        })

        if (this.todayCourses().length === 0) {
          Column({ space: 2 }) {
            EmptyBox({ icon: '☕️', text: '今天没有课，安排点自己的事吧', subColor: this.c().faint })
            if (this.nextClassOffset() > 0) {
              Text(this.nextClassText())
                .fontSize(12)
                .fontColor(this.c().primary)
                .backgroundColor(this.c().primarySoft)
                .borderRadius(10)
                .padding({ left: 14, right: 14, top: 7, bottom: 7 })
                .margin({ top: -14, bottom: 20 })
                .onClick(() => {
                  this.onNavigate(1);
                })
            }
          }
          .width('100%')
          .backgroundColor(this.c().card)
          .borderRadius(RADIUS_CARD)
        } else {
          Column({ space: 0 }) {
            ForEach(this.todayCourses(), (item: Course, index: number) => {
              Row({ space: 12 }) {
                Column({ space: 3 }) {
                  Text(slotRange(item.startSlot, item.endSlot).split('-')[0])
                    .fontSize(13)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(this.currentCourseId() === item.id ? this.c().onPrimary : courseColor(item.color))
                  Text('第' + item.startSlot + '-' + item.endSlot + '节')
                    .fontSize(9)
                    .fontColor(this.currentCourseId() === item.id ? this.c().onPrimary : this.c().faint)
                }
                .width(62)
                .padding({ top: 7, bottom: 7 })
                .backgroundColor(this.currentCourseId() === item.id ? courseColor(item.color) : this.c().cardAlt)
                .borderRadius(11)
                .alignItems(HorizontalAlign.Center)

                Column({ space: 5 }) {
                  Text(item.name)
                    .fontSize(15)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.c().text)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                  Text('📍 ' + item.location + (item.teacher.length > 0 ? ' · ' + item.teacher : ''))
                    .fontSize(11)
                    .fontColor(this.c().sub)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)

                if (this.currentCourseId() === item.id) {
                  Text('进行中')
                    .fontSize(9)
                    .fontColor(this.c().primary)
                    .backgroundColor(this.c().primarySoft)
                    .borderRadius(6)
                    .padding({ left: 6, right: 6, top: 3, bottom: 3 })
                } else {
                  Text('›')
                    .fontSize(16)
                    .fontColor(this.c().faint)
                }
              }
              .width('100%')
              .padding({ top: 11, bottom: 11, left: 14, right: 14 })
              .onClick(() => {
                EditBus.courseId = item.id;
                router.pushUrl({ url: 'pages/CourseEditPage' });
              })

              if (index !== this.todayCourses().length - 1) {
                Divider().color(this.c().line).strokeWidth(0.5).margin({ left: 88, right: 14 })
              }
            }, (item: Course) => item.id.toString())
          }
          .width('100%')
          .backgroundColor(this.c().card)
          .borderRadius(RADIUS_CARD)
          .shadow(cardShadow(this.c(), 1))
        }

        // 考试安排
        SectionTitle({
          title: '考试安排',
          action: this.nextExamTip(),
          mainColor: this.c().text,
          subColor: this.c().primary,
          onAction: () => {
            this.openNextExam();
          }
        })

        Column({ space: 0 }) {
          ForEach(this.exams(), (e: Exam, index: number) => {
            Row({ space: 12 }) {
              Column({ space: 0 }) {
                Text((new Date(e.startAt).getMonth() + 1) + '月')
                  .fontSize(9)
                  .fontColor(this.isExamPast(e) ? this.c().faint : this.c().primary)
                Text(new Date(e.startAt).getDate() + '')
                  .fontSize(21)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.isExamPast(e) ? this.c().faint : this.c().primary)
              }
              .width(46)
              .height(50)
              .justifyContent(FlexAlign.Center)
              .backgroundColor(this.isExamPast(e) ? this.c().cardAlt : this.c().primarySoft)
              .borderRadius(12)

              Column({ space: 4 }) {
                Text(e.course)
                  .fontSize(14)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.isExamPast(e) ? this.c().sub : this.c().text)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                Text(weekdayCN(dayOfWeek(e.startAt)) + ' ' + this.examTimeLabel(e) + ' · 第' + e.startSlot + '-' + e.endSlot + '节')
                  .fontSize(11)
                  .fontColor(this.c().sub)
                Text(e.code + ' · ' + e.credit + ' 学分 · ' + e.teacher + ' · ' + e.method)
                  .fontSize(10)
                  .fontColor(this.c().faint)
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)

              Text(this.examBadge(e))
                .fontSize(10)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.examBadgeFg(e))
                .backgroundColor(this.examBadgeBg(e))
                .borderRadius(7)
                .padding({ left: 8, right: 8, top: 4, bottom: 4 })
            }
            .width('100%')
            .padding({ top: 12, bottom: 12, left: 14, right: 14 })
            .onClick(() => {
              this.openExam(e);
            })

            if (index !== this.exams().length - 1) {
              Divider().color(this.c().line).strokeWidth(0.5).margin({ left: 72, right: 14 })
            }
          }, (e: Exam) => 'exam' + e.code)
        }
        .width('100%')
        .backgroundColor(this.c().card)
        .borderRadius(RADIUS_CARD)
        .shadow(cardShadow(this.c(), 1))

        // 临近截止
        SectionTitle({
          title: '临近截止',
          action: '全部作业',
          mainColor: this.c().text,
          subColor: this.c().sub,
          onAction: () => {
            this.onNavigate(2);
          }
        })

        if (this.pendingTasks().length === 0) {
          Column() {
            EmptyBox({ icon: '✅', text: '所有作业都完成了', subColor: this.c().faint })
          }
          .width('100%')
          .backgroundColor(this.c().card)
          .borderRadius(RADIUS_CARD)
        } else {
          Column({ space: 0 }) {
            ForEach(this.pendingTasks().slice(0, 3), (item: TaskItem, index: number) => {
              Row({ space: 12 }) {
                Column()
                  .width(8)
                  .height(8)
                  .borderRadius(4)
                  .backgroundColor(item.priority === 2 ? this.c().danger :
                    (item.priority === 1 ? this.c().warn : this.c().faint))

                Column({ space: 4 }) {
                  Text(item.title)
                    .fontSize(14)
                    .fontColor(this.c().text)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                  Text((item.courseName.length > 0 ? item.courseName + ' · ' : '') + formatMDHM(item.dueAt))
                    .fontSize(11)
                    .fontColor(this.c().faint)
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)

                Text(deadlineText(item.dueAt, this.nowTs))
                  .fontSize(10)
                  .fontColor(this.deadlineColor(item.dueAt, this.c()))
                  .backgroundColor(withAlpha(this.deadlineColor(item.dueAt, this.c()), 0.12))
                  .borderRadius(7)
                  .padding({ left: 8, right: 8, top: 4, bottom: 4 })
              }
              .width('100%')
              .padding({ top: 13, bottom: 13, left: 14, right: 14 })
              .onClick(() => {
                EditBus.taskId = item.id;
                router.pushUrl({ url: 'pages/TaskEditPage' });
              })

              if (index !== Math.min(3, this.pendingTasks().length) - 1) {
                Divider().color(this.c().line).strokeWidth(0.5).margin({ left: 34, right: 14 })
              }
            }, (item: TaskItem) => item.id.toString())
          }
          .width('100%')
          .backgroundColor(this.c().card)
          .borderRadius(RADIUS_CARD)
          .shadow(cardShadow(this.c(), 1))
        }

        // 校园通知
        SectionTitle({
          title: '校园通知',
          action: this.unreadCount() > 0 ? ('全部已读 · ' + this.unreadCount() + ' 条未读') : '已全部读过',
          mainColor: this.c().text,
          subColor: this.c().primary,
          onAction: () => {
            this.markAllRead();
          }
        })

        Column({ space: 0 }) {
          ForEach(this.homeNotices(), (n: Notice, index: number) => {
            Row({ space: 10 }) {
              Stack() {
                Text(this.isRead(n.id) ? '📄' : '🔔').fontSize(15)
              }
              .width(34)
              .height(34)
              .borderRadius(11)
              .backgroundColor(this.isRead(n.id) ? this.c().cardAlt : withAlpha(this.tagFg(n.tag), 0.12))
              .alignContent(Alignment.Center)

              Column({ space: 4 }) {
                Row({ space: 6 }) {
                  if (!this.isRead(n.id)) {
                    Column()
                      .width(6)
                      .height(6)
                      .borderRadius(3)
                      .backgroundColor(this.c().danger)
                  }
                  Text(n.title)
                    .fontSize(13)
                    .fontWeight(this.isRead(n.id) ? FontWeight.Normal : FontWeight.Medium)
                    .fontColor(this.isRead(n.id) ? this.c().sub : this.c().text)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .layoutWeight(1)
                }
                .width('100%')

                Row({ space: 6 }) {
                  TagPill({
                    text: n.tag,
                    bg: withAlpha(this.tagFg(n.tag), 0.12),
                    fg: this.tagFg(n.tag),
                    textSize: 9
                  })
                  Text(n.source + ' · ' + n.date)
                    .fontSize(10)
                    .fontColor(this.c().faint)
                }
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)

              Text('›')
                .fontSize(15)
                .fontColor(this.c().faint)
            }
            .width('100%')
            .padding({ top: 11, bottom: 11, left: 14, right: 14 })
            .onClick(() => {
              this.openNotice(n);
            })

            if (index !== this.homeNotices().length - 1) {
              Divider().color(this.c().line).strokeWidth(0.5).margin({ left: 58, right: 14 })
            }
          }, (n: Notice) => 'n' + n.id + (this.isRead(n.id) ? 'r' : 'u'))
        }
        .width('100%')
        .backgroundColor(this.c().card)
        .borderRadius(RADIUS_CARD)
        .shadow(cardShadow(this.c(), 1))

        // 快捷入口
        SectionTitle({
          title: '快捷入口',
          mainColor: this.c().text,
          subColor: this.c().sub
        })

        Row() {
          this.QuickAction('📝', '加作业', this.c().primarySoft, () => {
            EditBus.resetTask();
            router.pushUrl({ url: 'pages/TaskEditPage' });
          })
          this.QuickAction('📚', '加课程', this.c().accentSoft, () => {
            EditBus.resetCourse();
            router.pushUrl({ url: 'pages/CourseEditPage' });
          })
          this.QuickAction('🏫', '空教室', this.c().primarySoft, () => {
            AppStorage.setOrCreate<number>('campusSeg', 2);
            this.onNavigate(3);
          })
          this.QuickAction('💰', '记一笔', this.c().accentSoft, () => {
            AppStorage.setOrCreate<number>('meSeg', 1);
            this.onNavigate(4);
          })
        }
        .width('100%')
        .padding({ top: 16, bottom: 16 })
        .backgroundColor(this.c().card)
        .borderRadius(RADIUS_CARD)
        .shadow(cardShadow(this.c(), 1))

        Text('课表、作业、成绩记在这台设备上 · 校园集市可连服务器与同学实时互通')
          .fontSize(10)
          .fontColor(this.c().faint)
          .margin({ top: 4, bottom: 8 })
      }
      .width('100%')
      .padding({ left: this.wide ? 24 : 16, right: this.wide ? 24 : 16, top: 12, bottom: 20 })
    }
    .width('100%')
    .height('100%')
    .scrollBar(BarState.Off)
    .align(Alignment.Top)
  }

  private currentCourseId(): number {
    const now: Date = new Date(this.nowTs);
    const slot: number = currentSlot(now.getHours(), now.getMinutes());
    if (slot === 0) {
      return -1;
    }
    const d: number = dayOfWeek(this.nowTs);
    const week: number = this.curWeek();
    for (let i = 0; i < this.courses.length; i++) {
      const c: Course = this.courses[i];
      if (c.day === d && slot >= c.startSlot && slot <= c.endSlot && this.inWeek(c, week)) {
        return c.id;
      }
    }
    return -1;
  }
}