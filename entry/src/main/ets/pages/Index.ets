import { window } from '@kit.ArkUI';
import { Store } from '../db/Store';
import { Pref } from '../db/Pref';
import { AppCtx } from '../common/AppCtx';
import { Palette, paletteOf, heroColors, withAlpha } from '../common/Theme';
import { HomeView } from '../view/HomeView';
import { ScheduleView } from '../view/ScheduleView';
import { TaskView } from '../view/TaskView';
import { CampusView } from '../view/CampusView';
import { MeView } from '../view/MeView';

@Entry
@Component
struct Index {
  @StorageProp('darkMode') @Watch('onTheme') darkMode: boolean = false;
  @StorageProp('accent') accent: string = 'blue';
  @StorageProp('userName') userName: string = '王思茹';

  @State currentIndex: number = 0;
  @State winW: number = 360;
  @State ready: boolean = false;
  @State failed: boolean = false;

  private controller: TabsController = new TabsController();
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

  private isWide(): boolean {
    return this.winW >= 600;
  }

  private isLg(): boolean {
    return this.winW >= 840;
  }

  private cols(): number {
    if (this.winW >= 1080) {
      return 4;
    }
    if (this.winW >= 700) {
      return 3;
    }
    return 2;
  }

  aboutToAppear(): void {
    this.bootstrap();
  }

  async bootstrap(): Promise<void> {
    try {
      AppStorage.setOrCreate<number>('dataVersion', 0);
      AppStorage.setOrCreate<number>('campusSeg', 0);
      AppStorage.setOrCreate<number>('meSeg', 0);
      AppStorage.setOrCreate<number>('budget', 1500);
      AppStorage.setOrCreate<number>('termStart', new Date(2026, 8, 1).getTime());
      AppStorage.setOrCreate<string>('marketUrl', 'http://10.0.2.2:8787');
      AppStorage.setOrCreate<string>('deviceId', '');
      AppStorage.setOrCreate<string>('userName', '王思茹');

      await Pref.init();
      const dark: boolean = await Pref.getBool('darkMode', false);
      const accent: string = await Pref.getString('accent', 'blue');
      const name: string = await Pref.getString('userName', '王思茹');
      const budget: number = await Pref.getNumber('budget', 1500);
      const termStart: number = await Pref.getNumber('termStart', new Date(2026, 8, 1).getTime());
      const marketUrl: string = await Pref.getString('marketUrl', 'http://10.0.2.2:8787');
      let deviceId: string = await Pref.getString('deviceId', '');
      if (deviceId.length === 0) {
        deviceId = 'd' + Date.now().toString(36) + Math.floor(Math.random() * 1000000).toString(36);
        await Pref.putString('deviceId', deviceId);
      }

      AppStorage.setOrCreate<boolean>('darkMode', dark);
      AppStorage.setOrCreate<string>('accent', accent);
      AppStorage.setOrCreate<number>('budget', budget);
      AppStorage.setOrCreate<number>('termStart', termStart);
      AppStorage.setOrCreate<string>('userName', name);
      AppStorage.setOrCreate<string>('marketUrl', marketUrl);
      AppStorage.setOrCreate<string>('deviceId', deviceId);

      await Store.init();
      this.ready = true;
      this.applySystemBar();
    } catch (err) {
      this.failed = true;
      this.ready = true;
    }
  }

  onTheme(): void {
    this.applySystemBar();
  }

  private applySystemBar(): void {
    try {
      window.getLastWindow(AppCtx.get()).then((win: window.Window) => {
        win.setWindowSystemBarProperties({
          statusBarColor: this.darkMode ? '#0A0E16' : '#F3F5F9',
          statusBarContentColor: this.darkMode ? '#E9EEF7' : '#131A26',
          navigationBarColor: this.darkMode ? '#0A0E16' : '#F3F5F9',
          navigationBarContentColor: this.darkMode ? '#E9EEF7' : '#131A26'
        });
      }).catch((e: Error) => {
      });
    } catch (err) {
    }
  }

  @Builder
  TabItem(index: number, label: string, icon: string) {
    if (this.isWide()) {
      Row({ space: 10 }) {
        Column()
          .width(3)
          .height(20)
          .borderRadius(2)
          .backgroundColor(this.currentIndex === index ? this.c().primary : Color.Transparent)
        Text(icon).fontSize(18)
        if (this.isLg()) {
          Text(label)
            .fontSize(14)
            .fontWeight(this.currentIndex === index ? FontWeight.Medium : FontWeight.Normal)
            .fontColor(this.currentIndex === index ? this.c().primary : this.c().sub)
        }
      }
      .width('100%')
      .height(46)
      .padding({ left: this.isLg() ? 10 : 0 })
      .justifyContent(this.isLg() ? FlexAlign.Start : FlexAlign.Center)
      .backgroundColor(this.currentIndex === index ? this.c().primarySoft : Color.Transparent)
      .borderRadius(13)
      .margin({ left: 8, right: 8, top: 3, bottom: 3 })
    } else {
      Column({ space: 4 }) {
        Stack() {
          Text(icon).fontSize(18)
        }
        .width(46)
        .height(26)
        .borderRadius(13)
        .backgroundColor(this.currentIndex === index ? this.c().primarySoft : Color.Transparent)
        .alignContent(Alignment.Center)

        Text(label)
          .fontSize(10)
          .fontWeight(this.currentIndex === index ? FontWeight.Medium : FontWeight.Normal)
          .fontColor(this.currentIndex === index ? this.c().primary : this.c().faint)
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Center)
    }
  }

  /** 背景极光光斑 */
  @Builder
  Aurora() {
    Stack() {
      Column()
        .width(460)
        .height(460)
        .radialGradient({
          center: ['50%', '50%'],
          radius: 230,
          colors: [
            [withAlpha(heroColors(this.darkMode, this.accent)[0], this.darkMode ? 0.38 : 0.30), 0.0],
            [withAlpha('#FFFFFF', 0.0), 1.0]
          ]
        })
        .position({ x: -170, y: -210 })

      Column()
        .width(420)
        .height(420)
        .radialGradient({
          center: ['50%', '50%'],
          radius: 210,
          colors: [
            [withAlpha(heroColors(this.darkMode, this.accent)[1], this.darkMode ? 0.32 : 0.24), 0.0],
            [withAlpha('#FFFFFF', 0.0), 1.0]
          ]
        })
        .position({ x: this.winW - 190, y: 70 })
    }
    .width('100%')
    .height('100%')
    .clip(true)
    .hitTestBehavior(HitTestMode.None)
  }

  @Builder
  Splash() {
    Column({ space: 14 }) {
      Text('🎓').fontSize(46)
      Text('校园通')
        .fontSize(24)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.c().text)
      if (this.failed) {
        Text('数据库初始化失败，请重启应用')
          .fontSize(12)
          .fontColor(this.c().danger)
      } else {
        LoadingProgress()
          .width(28)
          .height(28)
          .color(this.c().primary)
      }
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .backgroundColor(this.c().bg)
  }

  build() {
    Stack() {
      this.Aurora()
      if (!this.ready) {
        this.Splash()
      } else {
        Tabs({ barPosition: this.isWide() ? BarPosition.Start : BarPosition.End, index: 0, controller: this.controller }) {
          TabContent() {
            HomeView({
              wide: this.isWide(),
              userName: this.userName,
              onNavigate: (i: number) => {
                this.currentIndex = i;
                this.controller.changeIndex(i);
              }
            })
          }
          .tabBar(this.TabItem(0, '首页', '🏠'))

          TabContent() {
            ScheduleView({ wide: this.isWide() })
          }
          .tabBar(this.TabItem(1, '课表', '📅'))

          TabContent() {
            TaskView({ wide: this.isWide() })
          }
          .tabBar(this.TabItem(2, '作业', '✅'))

          TabContent() {
            CampusView({ wide: this.isWide(), cols: this.cols() })
          }
          .tabBar(this.TabItem(3, '校园', '🏫'))

          TabContent() {
            MeView({ wide: this.isWide() })
          }
          .tabBar(this.TabItem(4, '我的', '👤'))
        }
        .barMode(BarMode.Fixed)
        .barBackgroundColor(this.c().card)
        .barWidth(this.isWide() ? (this.isLg() ? 208 : 74) : '100%')
        .barHeight(this.isWide() ? '100%' : 62)
        .vertical(this.isWide())
        .scrollable(false)
        .animationDuration(180)
        .backgroundColor(Color.Transparent)
        .width('100%')
        .height('100%')
        .onChange((index: number) => {
          this.currentIndex = index;
        })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.c().bg)
    .onAreaChange((oldValue: Area, newValue: Area) => {
      const w: number = Number(newValue.width);
      if (w > 0 && Math.abs(w - this.winW) > 1) {
        this.winW = w;
      }
    })
  }
}