import { promptAction } from '@kit.ArkUI';
import fs from '@ohos.file.fs';
import { Grade, Expense, scoreToPoint, Course, TaskItem, CampusItem } from '../model/Models';
import { Store } from '../db/Store';
import { Pref } from '../db/Pref';
import { Palette, paletteOf, RADIUS_CARD, ACCENT_LIST, AccentPreset, courseColor, heroColors, withAlpha, cardShadow } from '../common/Theme';
import { SectionTitle, EmptyBox, TagPill } from '../component/Common';
import { money, round1, formatMDHM } from '../common/DateUtil';
import { AppCtx } from '../common/AppCtx';
import { bumpData } from '../common/EditBus';
import { Notify } from '../service/Notify';
import { MarketApi, HealthResp } from '../service/MarketApi';

const ME_SEGS: string[] = ['成绩与绩点', '生活记账', '设置'];
const EXPENSE_CATS: string[] = ['餐饮', '交通', '学习', '娱乐', '购物', '其他'];

@Component
export struct MeView {
  @Prop wide: boolean = false;
  @StorageProp('userName') userName: string = '同学';
  @StorageProp('darkMode') darkMode: boolean = false;
  @StorageProp('accent') accent: string = 'blue';
  @StorageProp('dataVersion') @Watch('onData') dataVersion: number = 0;
  @StorageProp('meSeg') @Watch('onSeg') meSeg: number = 0;

  @State seg: number = 0;
  @State grades: Grade[] = [];
  @State expenses: Expense[] = [];
  @State budget: number = 1500;

  @State showGradeForm: boolean = false;
  @State gName: string = '';
  @State gCredit: string = '3';
  @State gScore: string = '';
  @State gType: number = 0;

  @State showExpenseForm: boolean = false;
  @State eAmount: string = '';
  @State eCategory: number = 0;
  @State eNote: string = '';

  @State nickInput: string = '';
  @State serverInput: string = '';
  @State testing: boolean = false;
  @State serverStatus: string = '';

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
    this.seg = this.meSeg;
    this.load();
    this.budget = AppStorage.get<number>('budget') ?? 1500;
    this.nickInput = this.userName;
    this.serverInput = AppStorage.get<string>('marketUrl') ?? '';
  }

  onData(): void {
    this.load();
  }

  onSeg(): void {
    this.seg = this.meSeg;
  }

  async load(): Promise<void> {
    this.grades = await Store.grades();
    this.expenses = await Store.expenses();
  }

  // ---------- 成绩计算 ----------

  private totalCredit(): number {
    let s: number = 0;
    for (let i = 0; i < this.grades.length; i++) {
      s += this.grades[i].credit;
    }
    return s;
  }

  private gpa(): number {
    let p: number = 0;
    let c: number = 0;
    for (let i = 0; i < this.grades.length; i++) {
      const g: Grade = this.grades[i];
      p += scoreToPoint(g.score) * g.credit;
      c += g.credit;
    }
    return c === 0 ? 0 : p / c;
  }

  private weightedScore(): number {
    let p: number = 0;
    let c: number = 0;
    for (let i = 0; i < this.grades.length; i++) {
      const g: Grade = this.grades[i];
      p += g.score * g.credit;
      c += g.credit;
    }
    return c === 0 ? 0 : p / c;
  }

  private async addGrade(): Promise<void> {
    const name: string = this.gName.trim();
    const credit: number = Number(this.gCredit);
    const score: number = Number(this.gScore);
    if (name.length === 0 || credit <= 0 || score <= 0 || score > 100) {
      promptAction.showToast({ message: '请填写课程名、学分和 0-100 的成绩' });
      return;
    }
    const g: Grade = new Grade();
    g.name = name;
    g.credit = credit;
    g.score = score;
    g.type = this.gType;
    g.term = '2026 秋';
    await Store.insertGrade(g);
    this.gName = '';
    this.gScore = '';
    this.gCredit = '3';
    this.showGradeForm = false;
    bumpData();
    promptAction.showToast({ message: '成绩已保存' });
  }

  private removeGrade(g: Grade): void {
    AlertDialog.show({
      title: '删除成绩',
      message: '「' + g.name + '」将被删除',
      primaryButton: { value: '取消', action: () => {
      } },
      secondaryButton: {
        value: '删除',
        fontColor: this.c().danger,
        action: () => {
          Store.deleteGrade(g.id).then(() => {
            bumpData();
          });
        }
      }
    });
  }

  // ---------- 记账 ----------

  private monthExpenses(): Expense[] {
    const d: Date = new Date();
    const start: number = new Date(d.getFullYear(), d.getMonth(), 1).getTime();
    const out: Expense[] = [];
    for (let i = 0; i < this.expenses.length; i++) {
      if (this.expenses[i].createdAt >= start) {
        out.push(this.expenses[i]);
      }
    }
    return out;
  }

  private monthTotal(): number {
    const list: Expense[] = this.monthExpenses();
    let s: number = 0;
    for (let i = 0; i < list.length; i++) {
      s += list[i].amount;
    }
    return s;
  }

  private catTotal(cat: string): number {
    const list: Expense[] = this.monthExpenses();
    let s: number = 0;
    for (let i = 0; i < list.length; i++) {
      if (list[i].category === cat) {
        s += list[i].amount;
      }
    }
    return s;
  }

  private async addExpense(): Promise<void> {
    const amount: number = Number(this.eAmount);
    if (amount <= 0) {
      promptAction.showToast({ message: '请输入正确金额' });
      return;
    }
    const e: Expense = new Expense();
    e.amount = amount;
    e.category = EXPENSE_CATS[this.eCategory];
    e.note = this.eNote.trim();
    e.createdAt = Date.now();
    await Store.insertExpense(e);
    this.eAmount = '';
    this.eNote = '';
    this.showExpenseForm = false;
    bumpData();
    promptAction.showToast({ message: '已记一笔 ' + money(amount) });
  }

  // ---------- 设置 ----------

  private async setDark(v: boolean): Promise<void> {
    AppStorage.setOrCreate<boolean>('darkMode', v);
    await Pref.putBool('darkMode', v);
  }

  private async setAccent(id: string): Promise<void> {
    AppStorage.setOrCreate<string>('accent', id);
    await Pref.putString('accent', id);
  }

  private async saveNick(): Promise<void> {
    const v: string = this.nickInput.trim();
    if (v.length === 0) {
      promptAction.showToast({ message: '昵称不能为空' });
      return;
    }
    AppStorage.setOrCreate<string>('userName', v);
    await Pref.putString('userName', v);
    promptAction.showToast({ message: '昵称已保存，发布内容时会显示「' + v + '」' });
  }

  private async saveServer(): Promise<void> {
    const norm: string = MarketApi.normalizeBase(this.serverInput);
    this.serverInput = norm;
    AppStorage.setOrCreate<string>('marketUrl', norm);
    await Pref.putString('marketUrl', norm);
    this.serverStatus = '';
    promptAction.showToast({ message: norm.length === 0 ? '已清空，集市使用本机模式' : '服务器地址已保存' });
  }

  private async testServer(): Promise<void> {
    if (this.testing) {
      return;
    }
    const base: string = MarketApi.normalizeBase(this.serverInput);
    if (base.length === 0) {
      promptAction.showToast({ message: '请先填写服务器地址' });
      return;
    }
    this.testing = true;
    this.serverStatus = '正在连接 ' + base + ' …';
    try {
      const h: HealthResp = await MarketApi.health(base);
      this.serverStatus = '连接成功 · ' + h.name + ' · 当前在线 ' + h.online + ' 人 · 共 ' + h.total + ' 条内容';
      promptAction.showToast({ message: '连接成功，在线 ' + h.online + ' 人' });
    } catch (err) {
      this.serverStatus = '连接失败：确认电脑已运行 server.mjs，地址和端口正确，手机和电脑在同一 Wi-Fi';
      promptAction.showToast({ message: '连接失败，请检查地址与网络' });
    }
    this.testing = false;
  }

  private async testNotify(): Promise<void> {
    const ok: boolean = await Notify.ensure();
    if (!ok) {
      promptAction.showToast({ message: '通知权限未开启' });
      return;
    }
    await Notify.publish(1001, '校园通提醒', '这是一条测试通知，说明通知能力已打通');
    promptAction.showToast({ message: '通知已发送' });
  }

  private async exportData(): Promise<void> {
    const courses: Course[] = await Store.courses();
    const tasks: TaskItem[] = await Store.tasks();
    const second: CampusItem[] = await Store.items(0);
    const lost: CampusItem[] = await Store.items(1);
    const found: CampusItem[] = await Store.items(2);
    const grades: Grade[] = await Store.grades();
    const expenses: Expense[] = await Store.expenses();
    const path: string = AppCtx.get().filesDir + '/campushub_export.json';
    const data: string = JSON.stringify({
      exportedAt: Date.now(),
      courses: courses,
      tasks: tasks,
      market: second,
      lost: lost,
      found: found,
      grades: grades,
      expenses: expenses
    });
    const file: fs.File = fs.openSync(path, fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
    fs.writeSync(file.fd, data);
    fs.closeSync(file);
    promptAction.showToast({ message: '已导出到沙箱：' + path });
  }

  private clearAll(): void {
    AlertDialog.show({
      title: '清空全部数据',
      message: '课程、作业、集市、成绩、账目都会被删除，且无法恢复',
      primaryButton: { value: '取消', action: () => {
      } },
      secondaryButton: {
        value: '确认清空',
        fontColor: this.c().danger,
        action: () => {
          Store.clearAll().then(() => {
            bumpData();
            promptAction.showToast({ message: '数据已清空' });
          });
        }
      }
    });
  }

  // ---------- UI ----------

  @Builder
  SegBar() {
    Row({ space: 4 }) {
      ForEach(ME_SEGS, (s: string, i: number) => {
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
            this.seg = i;
          })
      }, (s: string) => s)
    }
    .width('100%')
    .padding(4)
    .backgroundColor(this.c().cardAlt)
    .borderRadius(13)
  }

  @Builder
  InputBox(label: string, value: string, hint: string, onChange: (v: string) => void, numeric: boolean) {
    Column({ space: 5 }) {
      Text(label).fontSize(11).fontColor(this.c().sub).width('100%')
      TextInput({ text: value, placeholder: hint })
        .type(numeric ? InputType.NUMBER_DECIMAL : InputType.Normal)
        .fontSize(14)
        .fontColor(this.c().text)
        .placeholderColor(this.c().faint)
        .backgroundColor(this.c().cardAlt)
        .borderRadius(9)
        .padding({ left: 12, right: 12 })
        .height(40)
        .onChange((v: string) => {
          onChange(v);
        })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  GradeSection() {
    Column({ space: 12 }) {
      // 绩点总览
      Row() {
        Column({ space: 2 }) {
          Text(round1(this.gpa()))
            .fontSize(38)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.c().onPrimary)
          Text('GPA（4.0 制）')
            .fontSize(10)
            .fontColor(this.c().onPrimary)
            .opacity(0.85)
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Column({ space: 8 }) {
          Row() {
            Text('加权平均').fontSize(10).fontColor(this.c().onPrimary).opacity(0.85)
            Blank()
            Text(round1(this.weightedScore())).fontSize(14).fontWeight(FontWeight.Bold).fontColor(this.c().onPrimary)
          }.width('100%')
          Row() {
            Text('总学分').fontSize(10).fontColor(this.c().onPrimary).opacity(0.85)
            Blank()
            Text(round1(this.totalCredit())).fontSize(14).fontWeight(FontWeight.Bold).fontColor(this.c().onPrimary)
          }.width('100%')
          Row() {
            Text('课程数').fontSize(10).fontColor(this.c().onPrimary).opacity(0.85)
            Blank()
            Text(this.grades.length + '').fontSize(14).fontWeight(FontWeight.Bold).fontColor(this.c().onPrimary)
          }.width('100%')
        }
        .width('45%')
      }
      .width('100%')
      .padding(20)
      .linearGradient({
        angle: 135,
        colors: [[this.hc()[0], 0.0], [this.hc()[1], 1.0]]
      })
      .borderRadius(22)
      .shadow(cardShadow(this.c(), 2))

      SectionTitle({
        title: '成绩明细',
        action: this.showGradeForm ? '收起' : '录入成绩',
        mainColor: this.c().text,
        subColor: this.c().primary,
        onAction: () => {
          this.showGradeForm = !this.showGradeForm;
        }
      })

      if (this.showGradeForm) {
        Column({ space: 10 }) {
          this.InputBox('课程名称', this.gName, '如：操作系统', (v: string) => {
            this.gName = v;
          }, false)
          Row({ space: 10 }) {
            Column() {
              this.InputBox('学分', this.gCredit, '3', (v: string) => {
                this.gCredit = v;
              }, true)
            }.layoutWeight(1)
            Column() {
              this.InputBox('成绩', this.gScore, '90', (v: string) => {
                this.gScore = v;
              }, true)
            }.layoutWeight(1)
          }.width('100%')
          Row({ space: 8 }) {
            ForEach(['必修', '选修'], (t: string, i: number) => {
              Text(t)
                .fontSize(12)
                .fontColor(this.gType === i ? this.c().onPrimary : this.c().sub)
                .backgroundColor(this.gType === i ? this.c().primary : this.c().cardAlt)
                .padding({ left: 14, right: 14, top: 6, bottom: 6 })
                .borderRadius(8)
                .onClick(() => {
                  this.gType = i;
                })
            }, (t: string) => 'gt' + t)
            Blank()
            Text('保存')
              .fontSize(13)
              .fontColor(this.c().onPrimary)
              .backgroundColor(this.c().primary)
              .padding({ left: 18, right: 18, top: 7, bottom: 7 })
              .borderRadius(9)
              .onClick(() => {
                this.addGrade();
              })
          }.width('100%')
        }
        .width('100%')
        .padding(14)
        .backgroundColor(this.c().card)
        .borderRadius(RADIUS_CARD)
      }

      if (this.grades.length === 0) {
        Column() {
          EmptyBox({ icon: '📊', text: '还没有录入成绩', subColor: this.c().faint })
        }
        .width('100%')
        .backgroundColor(this.c().card)
        .borderRadius(RADIUS_CARD)
      } else {
        Column({ space: 10 }) {
          ForEach(this.grades, (g: Grade) => {
            Column({ space: 8 }) {
              Row() {
                Text(g.name)
                  .fontSize(14)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.c().text)
                TagPill({
                  text: g.type === 0 ? '必修' : '选修',
                  bg: this.c().cardAlt,
                  fg: this.c().sub,
                  textSize: 9
                })
                Blank()
                Text(g.score + '')
                  .fontSize(16)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(g.score >= 90 ? this.c().success : (g.score >= 60 ? this.c().text : this.c().danger))
                Text(' 学分 ' + g.credit)
                  .fontSize(10)
                  .fontColor(this.c().faint)
              }
              .width('100%')

              Stack({ alignContent: Alignment.Start }) {
                Row()
                  .width('100%')
                  .height(5)
                  .backgroundColor(this.c().cardAlt)
                  .borderRadius(3)
                Row()
                  .width(g.score + '%')
                  .height(5)
                  .backgroundColor(g.score >= 90 ? this.c().success : (g.score >= 60 ? this.c().primary : this.c().danger))
                  .borderRadius(3)
              }
              .width('100%')
            }
            .width('100%')
            .padding(13)
            .backgroundColor(this.c().card)
            .borderRadius(12)
            .gesture(LongPressGesture().onAction(() => {
              this.removeGrade(g);
            }))
          }, (g: Grade) => 'g' + g.id)
        }
        .width('100%')
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  ExpenseSection() {
    Column({ space: 12 }) {
      Row() {
        Column({ space: 2 }) {
          Text(money(this.monthTotal()))
            .fontSize(32)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.c().onPrimary)
          Text('本月支出 · 预算 ' + money(this.budget))
            .fontSize(10)
            .fontColor(this.c().onPrimary)
            .opacity(0.85)
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)

        Column({ space: 3 }) {
          Text(Math.round(this.monthTotal() / this.budget * 100) + '%')
            .fontSize(18)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.c().onPrimary)
          Text('预算已用')
            .fontSize(9)
            .fontColor(this.c().onPrimary)
            .opacity(0.85)
        }
        .alignItems(HorizontalAlign.End)
      }
      .width('100%')
      .padding(20)
      .linearGradient({
        angle: 135,
        colors: [[this.hc()[0], 0.0], [this.hc()[1], 1.0]]
      })
      .borderRadius(22)
      .shadow(cardShadow(this.c(), 2))

      SectionTitle({
        title: '分类支出',
        action: this.showExpenseForm ? '收起' : '记一笔',
        mainColor: this.c().text,
        subColor: this.c().primary,
        onAction: () => {
          this.showExpenseForm = !this.showExpenseForm;
        }
      })

      if (this.showExpenseForm) {
        Column({ space: 10 }) {
          this.InputBox('金额', this.eAmount, '0.00', (v: string) => {
            this.eAmount = v;
          }, true)
          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(EXPENSE_CATS, (cat: string, i: number) => {
              Text(cat)
                .fontSize(12)
                .fontColor(this.eCategory === i ? this.c().onPrimary : this.c().sub)
                .backgroundColor(this.eCategory === i ? this.c().primary : this.c().cardAlt)
                .padding({ left: 12, right: 12, top: 6, bottom: 6 })
                .borderRadius(8)
                .margin({ right: 6, bottom: 6 })
                .onClick(() => {
                  this.eCategory = i;
                })
            }, (cat: string) => 'cat' + cat)
          }
          .width('100%')
          this.InputBox('备注', this.eNote, '如：一饭午餐', (v: string) => {
            this.eNote = v;
          }, false)
          Text('保存这笔')
            .fontSize(13)
            .fontColor(this.c().onPrimary)
            .backgroundColor(this.c().primary)
            .padding({ left: 18, right: 18, top: 8, bottom: 8 })
            .borderRadius(9)
            .onClick(() => {
              this.addExpense();
            })
        }
        .width('100%')
        .padding(14)
        .backgroundColor(this.c().card)
        .borderRadius(RADIUS_CARD)
      }

      Column({ space: 12 }) {
        ForEach(EXPENSE_CATS, (cat: string, i: number) => {
          if (this.catTotal(cat) > 0) {
            Column({ space: 6 }) {
              Row() {
                Text(cat).fontSize(12).fontColor(this.c().text)
                Blank()
                Text(money(this.catTotal(cat))).fontSize(12).fontColor(this.c().sub)
              }.width('100%')
              Stack({ alignContent: Alignment.Start }) {
                Row().width('100%').height(4).backgroundColor(this.c().cardAlt).borderRadius(2)
                Row()
                  .width(Math.min(100, this.catTotal(cat) / Math.max(1, this.monthTotal()) * 100) + '%')
                  .height(4)
                  .backgroundColor(courseColor(i))
                  .borderRadius(2)
              }.width('100%')
            }.width('100%')
          }
        }, (cat: string) => 'catt' + cat)
      }
      .width('100%')
      .padding(14)
      .backgroundColor(this.c().card)
      .borderRadius(RADIUS_CARD)

      SectionTitle({
        title: '最近流水',
        mainColor: this.c().text,
        subColor: this.c().sub
      })

      if (this.expenses.length === 0) {
        Column() {
          EmptyBox({ icon: '💰', text: '还没有记账', subColor: this.c().faint })
        }
        .width('100%')
        .backgroundColor(this.c().card)
        .borderRadius(RADIUS_CARD)
      } else {
        Column() {
          ForEach(this.expenses.slice(0, 12), (e: Expense, i: number) => {
            Row({ space: 10 }) {
              Column() {
                Text(e.category.substring(0, 1))
                  .fontSize(13)
                  .fontColor(courseColor(EXPENSE_CATS.indexOf(e.category)))
              }
              .width(34)
              .height(34)
              .backgroundColor(this.c().cardAlt)
              .borderRadius(10)
              .justifyContent(FlexAlign.Center)
              .alignItems(HorizontalAlign.Center)

              Column({ space: 3 }) {
                Text(e.note.length > 0 ? e.note : e.category)
                  .fontSize(13)
                  .fontColor(this.c().text)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                Text(formatMDHM(e.createdAt))
                  .fontSize(10)
                  .fontColor(this.c().faint)
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)

              Text('-' + money(e.amount))
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.c().text)
            }
            .width('100%')
            .padding({ top: 10, bottom: 10, left: 12, right: 12 })
          }, (e: Expense) => 'e' + e.id)
        }
        .width('100%')
        .backgroundColor(this.c().card)
        .borderRadius(RADIUS_CARD)
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  SettingRow(label: string, value: string) {
    Row() {
      Text(label).fontSize(14).fontColor(this.c().text)
      Blank()
      Text(value).fontSize(12).fontColor(this.c().sub)
    }
    .width('100%')
    .padding({ top: 13, bottom: 13, left: 14, right: 14 })
  }

  @Builder
  SettingsSection() {
    Column({ space: 12 }) {
      // 个人信息
      Row({ space: 14 }) {
        Column() {
          Text(this.userName.substring(0, 1))
            .fontSize(22)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.c().onPrimary)
        }
        .width(58)
        .height(58)
        .backgroundColor(this.c().primary)
        .borderRadius(18)
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)

        Column({ space: 4 }) {
          Text(this.userName).fontSize(18).fontWeight(FontWeight.Bold).fontColor(this.c().text)
          Text('人工智能学院 · 2024 级').fontSize(11).fontColor(this.c().sub)
        }
        .alignItems(HorizontalAlign.Start)

        Blank()
      }
      .width('100%')
      .padding(16)
      .backgroundColor(this.c().card)
      .borderRadius(RADIUS_CARD)

      // 昵称
      Column({ space: 10 }) {
        Text('昵称').fontSize(14).fontColor(this.c().text).width('100%')
        Row({ space: 8 }) {
          TextInput({ text: this.nickInput, placeholder: '在集市里显示的名字' })
            .fontSize(14)
            .fontColor(this.c().text)
            .placeholderColor(this.c().faint)
            .backgroundColor(this.c().cardAlt)
            .borderRadius(9)
            .height(40)
            .padding({ left: 12, right: 12 })
            .layoutWeight(1)
            .onChange((v: string) => {
              this.nickInput = v;
            })
          Text('保存')
            .fontSize(13)
            .fontColor(this.c().onPrimary)
            .backgroundColor(this.c().primary)
            .padding({ left: 18, right: 18, top: 10, bottom: 10 })
            .borderRadius(9)
            .onClick(() => {
              this.saveNick();
            })
        }
        .width('100%')
        Text('发布集市内容、留言和点赞时，同学们看到的就是这个名字')
          .fontSize(10)
          .fontColor(this.c().faint)
          .width('100%')
      }
      .width('100%')
      .padding(14)
      .backgroundColor(this.c().card)
      .borderRadius(RADIUS_CARD)

      // 校园集市服务器
      Column({ space: 10 }) {
        Row({ space: 8 }) {
          Stack() {
            Text('🛰').fontSize(14)
          }
          .width(32)
          .height(32)
          .borderRadius(10)
          .backgroundColor(this.c().primarySoft)
          .alignContent(Alignment.Center)

          Column({ space: 2 }) {
            Text('校园集市服务器').fontSize(14).fontColor(this.c().text)
            Text('连上后可以看到同学们实时发布的内容').fontSize(10).fontColor(this.c().faint)
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)
        }
        .width('100%')

        TextInput({ text: this.serverInput, placeholder: 'http://10.0.2.2:8787' })
          .fontSize(13)
          .fontColor(this.c().text)
          .placeholderColor(this.c().faint)
          .backgroundColor(this.c().cardAlt)
          .borderRadius(9)
          .height(40)
          .padding({ left: 12, right: 12 })
          .onChange((v: string) => {
            this.serverInput = v;
          })

        Row({ space: 8 }) {
          Text('保存地址')
            .fontSize(13)
            .fontColor(this.c().onPrimary)
            .backgroundColor(this.c().primary)
            .padding({ left: 16, right: 16, top: 8, bottom: 8 })
            .borderRadius(9)
            .onClick(() => {
              this.saveServer();
            })
          Text(this.testing ? '测试中…' : '测试连接')
            .fontSize(13)
            .fontColor(this.c().primary)
            .backgroundColor(this.c().primarySoft)
            .padding({ left: 16, right: 16, top: 8, bottom: 8 })
            .borderRadius(9)
            .opacity(this.testing ? 0.6 : 1)
            .onClick(() => {
              this.testServer();
            })
          Blank()
          if (this.testing) {
            LoadingProgress().width(18).height(18).color(this.c().primary)
          }
        }
        .width('100%')

        if (this.serverStatus.length > 0) {
          Text(this.serverStatus)
            .fontSize(11)
            .fontColor(this.serverStatus.startsWith('连接成功') ? this.c().success : this.c().sub)
            .width('100%')
            .lineHeight(17)
        }

        Column({ space: 3 }) {
          Text('· 电脑上运行：node server\\server.mjs')
            .fontSize(10)
            .fontColor(this.c().faint)
            .width('100%')
          Text('· 模拟器填 http://10.0.2.2:8787；真机填电脑的局域网 IP，如 http://192.168.1.8:8787')
            .fontSize(10)
            .fontColor(this.c().faint)
            .width('100%')
            .lineHeight(15)
          Text('· 清空地址并保存则回到「本机模式」，内容只保存在这台设备上')
            .fontSize(10)
            .fontColor(this.c().faint)
            .width('100%')
            .lineHeight(15)
        }
        .width('100%')
        .padding(10)
        .backgroundColor(this.c().cardAlt)
        .borderRadius(9)
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .padding(14)
      .backgroundColor(this.c().card)
      .borderRadius(RADIUS_CARD)

      // 外观
      Column() {
        Row() {
          Column({ space: 3 }) {
            Text('深色模式').fontSize(14).fontColor(this.c().text)
            Text('跟随你的眼睛，夜里更舒服').fontSize(10).fontColor(this.c().faint)
          }
          .alignItems(HorizontalAlign.Start)
          Blank()
          Toggle({ type: ToggleType.Switch, isOn: this.darkMode })
            .selectedColor(this.c().primary)
            .onChange((isOn: boolean) => {
              this.setDark(isOn);
            })
        }
        .width('100%')
        .padding(14)

        Divider().color(this.c().line).strokeWidth(0.5).margin({ left: 14, right: 14 })

        Column({ space: 10 }) {
          Text('主题色').fontSize(14).fontColor(this.c().text).width('100%')
          Row({ space: 12 }) {
            ForEach(ACCENT_LIST, (a: AccentPreset) => {
              Column({ space: 5 }) {
                Stack() {
                  if (this.accent === a.id) {
                    Text('✓').fontSize(13).fontColor('#FFFFFF')
                  }
                }
                .width(34)
                .height(34)
                .backgroundColor(a.light)
                .borderRadius(17)
                .alignContent(Alignment.Center)
                Text(a.name).fontSize(9).fontColor(this.c().sub)
              }
              .onClick(() => {
                this.setAccent(a.id);
              })
            }, (a: AccentPreset) => a.id)
          }
          .width('100%')
        }
        .width('100%')
        .padding(14)
      }
      .width('100%')
      .backgroundColor(this.c().card)
      .borderRadius(RADIUS_CARD)

      // 功能
      Column() {
        Row({ space: 12 }) {
          Stack() {
            Text('🔔').fontSize(14)
          }
          .width(32)
          .height(32)
          .borderRadius(10)
          .backgroundColor(this.c().primarySoft)
          .alignContent(Alignment.Center)

          Text('发送测试通知').fontSize(14).fontColor(this.c().text)
          Blank()
          Text('通知能力').fontSize(11).fontColor(this.c().faint)
        }
        .width('100%')
        .padding(14)
        .onClick(() => {
          this.testNotify();
        })

        Divider().color(this.c().line).strokeWidth(0.5).margin({ left: 58, right: 14 })

        Row({ space: 12 }) {
          Stack() {
            Text('📤').fontSize(14)
          }
          .width(32)
          .height(32)
          .borderRadius(10)
          .backgroundColor(this.c().primarySoft)
          .alignContent(Alignment.Center)

          Text('导出数据为 JSON').fontSize(14).fontColor(this.c().text)
          Blank()
          Text('文件能力').fontSize(11).fontColor(this.c().faint)
        }
        .width('100%')
        .padding(14)
        .onClick(() => {
          this.exportData();
        })

        Divider().color(this.c().line).strokeWidth(0.5).margin({ left: 58, right: 14 })

        Row({ space: 12 }) {
          Stack() {
            Text('🗑').fontSize(14)
          }
          .width(32)
          .height(32)
          .borderRadius(10)
          .backgroundColor(withAlpha(this.c().danger, 0.12))
          .alignContent(Alignment.Center)

          Text('清空全部数据').fontSize(14).fontColor(this.c().danger)
          Blank()
          Text('谨慎操作').fontSize(11).fontColor(this.c().faint)
        }
        .width('100%')
        .padding(14)
        .onClick(() => {
          this.clearAll();
        })
      }
      .width('100%')
      .backgroundColor(this.c().card)
      .borderRadius(RADIUS_CARD)

      Column({ space: 6 }) {
        Text('校园通 CampusHub · v1.1.4')
          .fontSize(11)
          .fontColor(this.c().sub)
        Text('ArkTS + ArkUI · 关系型数据库 · 网络 · 相机 · 通知 · 文件 · 响应式三端布局')
          .fontSize(9)
          .fontColor(this.c().faint)
      }
      .width('100%')
      .padding(16)
      .backgroundColor(this.c().cardAlt)
      .borderRadius(RADIUS_CARD)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  build() {
    Column() {
      Row() {
        Column({ space: 4 }) {
          Text('我的')
            .fontSize(this.wide ? 24 : 20)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.c().text)
          Text(this.userName + ' · 人工智能学院')
            .fontSize(11)
            .fontColor(this.c().sub)
        }
        .alignItems(HorizontalAlign.Start)
        Blank()
      }
      .width('100%')
      .padding({ left: this.wide ? 24 : 16, right: this.wide ? 24 : 16, top: 14, bottom: 10 })

      Column({ space: 12 }) {
        this.SegBar()
        Scroll() {
          Column() {
            if (this.seg === 0) {
              this.GradeSection()
            } else if (this.seg === 1) {
              this.ExpenseSection()
            } else {
              this.SettingsSection()
            }
            Column().height(20)
          }
          .width('100%')
        }
        .layoutWeight(1)
        .scrollBar(BarState.Off)
        .align(Alignment.Top)
      }
      .layoutWeight(1)
      .padding({ left: this.wide ? 24 : 16, right: this.wide ? 24 : 16 })
    }
    .width('100%')
    .height('100%')
  }
}