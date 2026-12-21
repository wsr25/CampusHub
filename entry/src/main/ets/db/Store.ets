import relationalStore from '@ohos.data.relationalStore';
import { Course, TaskItem, CampusItem, Grade, Expense } from '../model/Models';
import { AppCtx } from '../common/AppCtx';
import { Pref } from './Pref';

const SQL_COURSE: string = `CREATE TABLE IF NOT EXISTS courses (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL,
  teacher TEXT,
  location TEXT,
  day INTEGER,
  startSlot INTEGER,
  endSlot INTEGER,
  weekStart INTEGER,
  weekEnd INTEGER,
  parity INTEGER,
  color INTEGER,
  note TEXT
)`;

const SQL_TASK: string = `CREATE TABLE IF NOT EXISTS tasks (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  title TEXT NOT NULL,
  detail TEXT,
  courseName TEXT,
  dueAt INTEGER,
  priority INTEGER,
  done INTEGER,
  createdAt INTEGER
)`;

const SQL_ITEM: string = `CREATE TABLE IF NOT EXISTS items (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  kind INTEGER,
  title TEXT NOT NULL,
  descr TEXT,
  price REAL,
  contact TEXT,
  imagePath TEXT,
  category TEXT,
  status INTEGER,
  createdAt INTEGER
)`;

const SQL_GRADE: string = `CREATE TABLE IF NOT EXISTS grades (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL,
  credit REAL,
  score REAL,
  type INTEGER,
  term TEXT
)`;

const SQL_EXPENSE: string = `CREATE TABLE IF NOT EXISTS expenses (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  amount REAL,
  category TEXT,
  note TEXT,
  createdAt INTEGER
)`;

export class Store {
  private static rdb: relationalStore.RdbStore | undefined = undefined;
  /** 初始化只跑一次：并发/重复调用共用同一个 Promise，避免两次播种互相打架 */
  private static initTask: Promise<void> | undefined = undefined;

  /**
   * 内存兜底模式：数据库不可用（比如在 DevEco 预览器里 RDB 是空壳，写进去读不出来）时，
   * 所有数据改放内存，界面照样完整可用，只是退出后不持久化。
   */
  private static mem: boolean = false;
  private static memSeq: number = 1;
  private static mCourses: Course[] = [];
  private static mTasks: TaskItem[] = [];
  private static mItems: CampusItem[] = [];
  private static mGrades: Grade[] = [];
  private static mExpenses: Expense[] = [];

  static isMemoryMode(): boolean {
    return Store.mem;
  }

  private static nextId(): number {
    const id: number = Store.memSeq;
    Store.memSeq = Store.memSeq + 1;
    return id;
  }

  private static enterMemoryMode(): void {
    Store.rdb = undefined;
    Store.mem = true;
    Store.memSeq = 1;
    Store.mCourses = [];
    Store.mTasks = [];
    Store.mItems = [];
    Store.mGrades = [];
    Store.mExpenses = [];
  }

  static init(): Promise<void> {
    if (Store.initTask === undefined) {
      Store.initTask = Store.doInit();
    }
    return Store.initTask;
  }

  private static async doInit(): Promise<void> {
    try {
      const ctx = AppCtx.get();
      const cfg: relationalStore.StoreConfig = {
        name: 'campushub.db',
        securityLevel: relationalStore.SecurityLevel.S1
      };
      const db: relationalStore.RdbStore = await relationalStore.getRdbStore(ctx, cfg);
      await db.executeSql(SQL_COURSE);
      await db.executeSql(SQL_TASK);
      await db.executeSql(SQL_ITEM);
      await db.executeSql(SQL_GRADE);
      await db.executeSql(SQL_EXPENSE);
      Store.rdb = db;
      await Pref.init();
      await Store.seedIfEmpty();
      await Store.upgradeCourseSeed();
      // 校验：写进去的课表能不能读出来；读不出来说明这个环境的数据库是空壳
      const check: Course[] = await Store.courses();
      if (check.length === 0) {
        Store.enterMemoryMode();
        await Store.seedIfEmpty();
      }
    } catch (err) {
      // 数据库或偏好存储不可用（如预览器环境）→ 降级到内存模式，保证界面有内容
      Store.enterMemoryMode();
      try {
        await Store.seedIfEmpty();
      } catch (e) {
      }
    }
  }

  // ---------------- 内存模式用的拷贝工具 ----------------

  private static copyCourse(c: Course): Course {
    const n: Course = new Course();
    n.id = c.id;
    n.name = c.name;
    n.teacher = c.teacher;
    n.location = c.location;
    n.day = c.day;
    n.startSlot = c.startSlot;
    n.endSlot = c.endSlot;
    n.weekStart = c.weekStart;
    n.weekEnd = c.weekEnd;
    n.parity = c.parity;
    n.color = c.color;
    n.note = c.note;
    return n;
  }

  private static copyTask(t: TaskItem): TaskItem {
    const n: TaskItem = new TaskItem();
    n.id = t.id;
    n.title = t.title;
    n.detail = t.detail;
    n.courseName = t.courseName;
    n.dueAt = t.dueAt;
    n.priority = t.priority;
    n.done = t.done;
    n.createdAt = t.createdAt;
    return n;
  }

  private static copyItem(it: CampusItem): CampusItem {
    const n: CampusItem = new CampusItem();
    n.id = it.id;
    n.kind = it.kind;
    n.title = it.title;
    n.desc = it.desc;
    n.price = it.price;
    n.contact = it.contact;
    n.imagePath = it.imagePath;
    n.category = it.category;
    n.status = it.status;
    n.createdAt = it.createdAt;
    return n;
  }

  private static copyGrade(g: Grade): Grade {
    const n: Grade = new Grade();
    n.id = g.id;
    n.name = g.name;
    n.credit = g.credit;
    n.score = g.score;
    n.type = g.type;
    n.term = g.term;
    return n;
  }

  private static copyExpense(e: Expense): Expense {
    const n: Expense = new Expense();
    n.id = e.id;
    n.amount = e.amount;
    n.category = e.category;
    n.note = e.note;
    n.createdAt = e.createdAt;
    return n;
  }

  /**
   * 课表种子升级：
   * - V2：把最初的演示课表替换为真实课表
   * - V3：按教务系统选课列表校准（补教师 / 学分 / 课程号 / 精确周次），并移除「劳动教育」
   * 只有检测到还是旧的种子课表才会替换，不会动用户自己添加或修改过的课表
   */
  private static async upgradeCourseSeed(): Promise<void> {
    const done: boolean = await Pref.getBool('courseSeedV3', false);
    const list: Course[] = await Store.courses();
    if (done) {
      // 自愈：已标记升级过，但课程表却是空的（比如之前写入被中断），补回一次真实课表
      if (list.length === 0) {
        await Store.insertSeedCourses();
      }
      return;
    }
    let needReset: boolean = false;
    for (let i = 0; i < list.length; i++) {
      const name: string = list[i].name;
      if (name === '鸿蒙应用开发' || name === '人工智能导论' || name === '编译原理' || name === '大学英语') {
        needReset = true; // V1 演示课表
      }
      if (name === '劳动教育') {
        needReset = true; // V2 课表里的「劳动教育」
      }
      if (name === '数值计算方法' && list[i].teacher.length === 0) {
        needReset = true; // V2 课表没有教师信息
      }
    }
    if (needReset) {
      await Store.db().executeSql('DELETE FROM courses');
      await Store.insertSeedCourses();
    }
    await Pref.putBool('courseSeedV3', true);
  }

  private static db(): relationalStore.RdbStore {
    return Store.rdb as relationalStore.RdbStore;
  }

  // ---------------- 课程 ----------------

  private static mapCourse(rs: relationalStore.ResultSet): Course {
    const c: Course = new Course();
    c.id = rs.getLong(rs.getColumnIndex('id'));
    c.name = rs.getString(rs.getColumnIndex('name'));
    c.teacher = rs.getString(rs.getColumnIndex('teacher'));
    c.location = rs.getString(rs.getColumnIndex('location'));
    c.day = rs.getLong(rs.getColumnIndex('day'));
    c.startSlot = rs.getLong(rs.getColumnIndex('startSlot'));
    c.endSlot = rs.getLong(rs.getColumnIndex('endSlot'));
    c.weekStart = rs.getLong(rs.getColumnIndex('weekStart'));
    c.weekEnd = rs.getLong(rs.getColumnIndex('weekEnd'));
    c.parity = rs.getLong(rs.getColumnIndex('parity'));
    c.color = rs.getLong(rs.getColumnIndex('color'));
    c.note = rs.getString(rs.getColumnIndex('note'));
    return c;
  }

  static async courses(): Promise<Course[]> {
    if (Store.mem) {
      return Store.memCourseList();
    }
    const p: relationalStore.RdbPredicates = new relationalStore.RdbPredicates('courses');
    p.orderByAsc('day');
    p.orderByAsc('startSlot');
    try {
      const rs: relationalStore.ResultSet = await Store.db().query(p);
      const list: Course[] = [];
      while (rs.goToNextRow()) {
        list.push(Store.mapCourse(rs));
      }
      rs.close();
      return list;
    } catch (err) {
      // 数据库读不出来（例如预览器里 RdbStore 是空壳、rdb 被置空）：自动切内存模式兜底，绝不抛异常
      if (!Store.mem) {
        Store.enterMemoryMode();
        try {
          await Store.seedIfEmpty();
        } catch (e) {
        }
      }
      return Store.memCourseList();
    }
  }

  /** 内存模式下按星期、起始节次排好序的课程副本 */
  private static memCourseList(): Course[] {
    const list: Course[] = [];
    for (let i = 0; i < Store.mCourses.length; i++) {
      list.push(Store.copyCourse(Store.mCourses[i]));
    }
    for (let i = 1; i < list.length; i++) {
      const cur: Course = list[i];
      let j: number = i - 1;
      while (j >= 0 && (list[j].day > cur.day || (list[j].day === cur.day && list[j].startSlot > cur.startSlot))) {
        list[j + 1] = list[j];
        j--;
      }
      list[j + 1] = cur;
    }
    return list;
  }

  static async courseById(id: number): Promise<Course | undefined> {
    if (Store.mem) {
      for (let i = 0; i < Store.mCourses.length; i++) {
        if (Store.mCourses[i].id === id) {
          return Store.copyCourse(Store.mCourses[i]);
        }
      }
      return undefined;
    }
    const p: relationalStore.RdbPredicates = new relationalStore.RdbPredicates('courses');
    p.equalTo('id', id);
    const rs: relationalStore.ResultSet = await Store.db().query(p);
    let c: Course | undefined = undefined;
    if (rs.goToNextRow()) {
      c = Store.mapCourse(rs);
    }
    rs.close();
    return c;
  }

  static async insertCourse(c: Course): Promise<number> {
    if (Store.mem) {
      const n: Course = Store.copyCourse(c);
      n.id = Store.nextId();
      Store.mCourses.push(n);
      return n.id;
    }
    const vb: relationalStore.ValuesBucket = {
      name: c.name,
      teacher: c.teacher,
      location: c.location,
      day: c.day,
      startSlot: c.startSlot,
      endSlot: c.endSlot,
      weekStart: c.weekStart,
      weekEnd: c.weekEnd,
      parity: c.parity,
      color: c.color,
      note: c.note
    };
    return await Store.db().insert('courses', vb);
  }

  static async updateCourse(c: Course): Promise<number> {
    if (Store.mem) {
      for (let i = 0; i < Store.mCourses.length; i++) {
        if (Store.mCourses[i].id === c.id) {
          Store.mCourses[i] = Store.copyCourse(c);
          return 1;
        }
      }
      return 0;
    }
    const vb: relationalStore.ValuesBucket = {
      name: c.name,
      teacher: c.teacher,
      location: c.location,
      day: c.day,
      startSlot: c.startSlot,
      endSlot: c.endSlot,
      weekStart: c.weekStart,
      weekEnd: c.weekEnd,
      parity: c.parity,
      color: c.color,
      note: c.note
    };
    const p: relationalStore.RdbPredicates = new relationalStore.RdbPredicates('courses');
    p.equalTo('id', c.id);
    return await Store.db().update(vb, p);
  }

  static async deleteCourse(id: number): Promise<number> {
    if (Store.mem) {
      for (let i = 0; i < Store.mCourses.length; i++) {
        if (Store.mCourses[i].id === id) {
          Store.mCourses.splice(i, 1);
          return 1;
        }
      }
      return 0;
    }
    const p: relationalStore.RdbPredicates = new relationalStore.RdbPredicates('courses');
    p.equalTo('id', id);
    return await Store.db().delete(p);
  }

  // ---------------- 任务 ----------------

  private static mapTask(rs: relationalStore.ResultSet): TaskItem {
    const t: TaskItem = new TaskItem();
    t.id = rs.getLong(rs.getColumnIndex('id'));
    t.title = rs.getString(rs.getColumnIndex('title'));
    t.detail = rs.getString(rs.getColumnIndex('detail'));
    t.courseName = rs.getString(rs.getColumnIndex('courseName'));
    t.dueAt = rs.getLong(rs.getColumnIndex('dueAt'));
    t.priority = rs.getLong(rs.getColumnIndex('priority'));
    t.done = rs.getLong(rs.getColumnIndex('done'));
    t.createdAt = rs.getLong(rs.getColumnIndex('createdAt'));
    return t;
  }

  static async tasks(): Promise<TaskItem[]> {
    if (Store.mem) {
      const list: TaskItem[] = [];
      for (let i = 0; i < Store.mTasks.length; i++) {
        list.push(Store.copyTask(Store.mTasks[i]));
      }
      for (let i = 1; i < list.length; i++) {
        const cur: TaskItem = list[i];
        let j: number = i - 1;
        while (j >= 0 && (list[j].done > cur.done || (list[j].done === cur.done && list[j].dueAt > cur.dueAt))) {
          list[j + 1] = list[j];
          j--;
        }
        list[j + 1] = cur;
      }
      return list;
    }
    const p: relationalStore.RdbPredicates = new relationalStore.RdbPredicates('tasks');
    p.orderByAsc('done');
    p.orderByAsc('dueAt');
    const rs: relationalStore.ResultSet = await Store.db().query(p);
    const list: TaskItem[] = [];
    while (rs.goToNextRow()) {
      list.push(Store.mapTask(rs));
    }
    rs.close();
    return list;
  }

  static async taskById(id: number): Promise<TaskItem | undefined> {
    if (Store.mem) {
      for (let i = 0; i < Store.mTasks.length; i++) {
        if (Store.mTasks[i].id === id) {
          return Store.copyTask(Store.mTasks[i]);
        }
      }
      return undefined;
    }
    const p: relationalStore.RdbPredicates = new relationalStore.RdbPredicates('tasks');
    p.equalTo('id', id);
    const rs: relationalStore.ResultSet = await Store.db().query(p);
    let t: TaskItem | undefined = undefined;
    if (rs.goToNextRow()) {
      t = Store.mapTask(rs);
    }
    rs.close();
    return t;
  }

  static async insertTask(t: TaskItem): Promise<number> {
    if (Store.mem) {
      const n: TaskItem = Store.copyTask(t);
      n.id = Store.nextId();
      Store.mTasks.push(n);
      return n.id;
    }
    const vb: relationalStore.ValuesBucket = {
      title: t.title,
      detail: t.detail,
      courseName: t.courseName,
      dueAt: t.dueAt,
      priority: t.priority,
      done: t.done,
      createdAt: t.createdAt
    };
    return await Store.db().insert('tasks', vb);
  }

  static async updateTask(t: TaskItem): Promise<number> {
    if (Store.mem) {
      for (let i = 0; i < Store.mTasks.length; i++) {
        if (Store.mTasks[i].id === t.id) {
          Store.mTasks[i] = Store.copyTask(t);
          return 1;
        }
      }
      return 0;
    }
    const vb: relationalStore.ValuesBucket = {
      title: t.title,
      detail: t.detail,
      courseName: t.courseName,
      dueAt: t.dueAt,
      priority: t.priority,
      done: t.done,
      createdAt: t.createdAt
    };
    const p: relationalStore.RdbPredicates = new relationalStore.RdbPredicates('tasks');
    p.equalTo('id', t.id);
    return await Store.db().update(vb, p);
  }

  static async deleteTask(id: number): Promise<number> {
    if (Store.mem) {
      for (let i = 0; i < Store.mTasks.length; i++) {
        if (Store.mTasks[i].id === id) {
          Store.mTasks.splice(i, 1);
          return 1;
        }
      }
      return 0;
    }
    const p: relationalStore.RdbPredicates = new relationalStore.RdbPredicates('tasks');
    p.equalTo('id', id);
    return await Store.db().delete(p);
  }

  static async setTaskDone(id: number, done: number): Promise<void> {
    if (Store.mem) {
      for (let i = 0; i < Store.mTasks.length; i++) {
        if (Store.mTasks[i].id === id) {
          Store.mTasks[i].done = done;
          return;
        }
      }
      return;
    }
    const vb: relationalStore.ValuesBucket = { done: done };
    const p: relationalStore.RdbPredicates = new relationalStore.RdbPredicates('tasks');
    p.equalTo('id', id);
    await Store.db().update(vb, p);
  }

  // ---------------- 校园集市 ----------------

  private static mapItem(rs: relationalStore.ResultSet): CampusItem {
    const it: CampusItem = new CampusItem();
    it.id = rs.getLong(rs.getColumnIndex('id'));
    it.kind = rs.getLong(rs.getColumnIndex('kind'));
    it.title = rs.getString(rs.getColumnIndex('title'));
    it.desc = rs.getString(rs.getColumnIndex('descr'));
    it.price = rs.getDouble(rs.getColumnIndex('price'));
    it.contact = rs.getString(rs.getColumnIndex('contact'));
    it.imagePath = rs.getString(rs.getColumnIndex('imagePath'));
    it.category = rs.getString(rs.getColumnIndex('category'));
    it.status = rs.getLong(rs.getColumnIndex('status'));
    it.createdAt = rs.getLong(rs.getColumnIndex('createdAt'));
    return it;
  }

  static async items(kind: number): Promise<CampusItem[]> {
    if (Store.mem) {
      const list: CampusItem[] = [];
      for (let i = 0; i < Store.mItems.length; i++) {
        if (Store.mItems[i].kind === kind) {
          list.push(Store.copyItem(Store.mItems[i]));
        }
      }
      for (let i = 1; i < list.length; i++) {
        const cur: CampusItem = list[i];
        let j: number = i - 1;
        while (j >= 0 && list[j].createdAt < cur.createdAt) {
          list[j + 1] = list[j];
          j--;
        }
        list[j + 1] = cur;
      }
      return list;
    }
    const p: relationalStore.RdbPredicates = new relationalStore.RdbPredicates('items');
    p.equalTo('kind', kind);
    p.orderByDesc('createdAt');
    const rs: relationalStore.ResultSet = await Store.db().query(p);
    const list: CampusItem[] = [];
    while (rs.goToNextRow()) {
      list.push(Store.mapItem(rs));
    }
    rs.close();
    return list;
  }

  static async itemById(id: number): Promise<CampusItem | undefined> {
    if (Store.mem) {
      for (let i = 0; i < Store.mItems.length; i++) {
        if (Store.mItems[i].id === id) {
          return Store.copyItem(Store.mItems[i]);
        }
      }
      return undefined;
    }
    const p: relationalStore.RdbPredicates = new relationalStore.RdbPredicates('items');
    p.equalTo('id', id);
    const rs: relationalStore.ResultSet = await Store.db().query(p);
    let it: CampusItem | undefined = undefined;
    if (rs.goToNextRow()) {
      it = Store.mapItem(rs);
    }
    rs.close();
    return it;
  }

  static async insertItem(it: CampusItem): Promise<number> {
    if (Store.mem) {
      const n: CampusItem = Store.copyItem(it);
      n.id = Store.nextId();
      Store.mItems.push(n);
      return n.id;
    }
    const vb: relationalStore.ValuesBucket = {
      kind: it.kind,
      title: it.title,
      descr: it.desc,
      price: it.price,
      contact: it.contact,
      imagePath: it.imagePath,
      category: it.category,
      status: it.status,
      createdAt: it.createdAt
    };
    return await Store.db().insert('items', vb);
  }

  static async updateItem(it: CampusItem): Promise<number> {
    if (Store.mem) {
      for (let i = 0; i < Store.mItems.length; i++) {
        if (Store.mItems[i].id === it.id) {
          Store.mItems[i] = Store.copyItem(it);
          return 1;
        }
      }
      return 0;
    }
    const vb: relationalStore.ValuesBucket = {
      kind: it.kind,
      title: it.title,
      descr: it.desc,
      price: it.price,
      contact: it.contact,
      imagePath: it.imagePath,
      category: it.category,
      status: it.status,
      createdAt: it.createdAt
    };
    const p: relationalStore.RdbPredicates = new relationalStore.RdbPredicates('items');
    p.equalTo('id', it.id);
    return await Store.db().update(vb, p);
  }

  static async deleteItem(id: number): Promise<number> {
    if (Store.mem) {
      for (let i = 0; i < Store.mItems.length; i++) {
        if (Store.mItems[i].id === id) {
          Store.mItems.splice(i, 1);
          return 1;
        }
      }
      return 0;
    }
    const p: relationalStore.RdbPredicates = new relationalStore.RdbPredicates('items');
    p.equalTo('id', id);
    return await Store.db().delete(p);
  }

  // ---------------- 成绩 ----------------

  private static mapGrade(rs: relationalStore.ResultSet): Grade {
    const g: Grade = new Grade();
    g.id = rs.getLong(rs.getColumnIndex('id'));
    g.name = rs.getString(rs.getColumnIndex('name'));
    g.credit = rs.getDouble(rs.getColumnIndex('credit'));
    g.score = rs.getDouble(rs.getColumnIndex('score'));
    g.type = rs.getLong(rs.getColumnIndex('type'));
    g.term = rs.getString(rs.getColumnIndex('term'));
    return g;
  }

  static async grades(): Promise<Grade[]> {
    if (Store.mem) {
      const list: Grade[] = [];
      for (let i = Store.mGrades.length - 1; i >= 0; i--) {
        list.push(Store.copyGrade(Store.mGrades[i]));
      }
      return list;
    }
    const p: relationalStore.RdbPredicates = new relationalStore.RdbPredicates('grades');
    p.orderByDesc('id');
    const rs: relationalStore.ResultSet = await Store.db().query(p);
    const list: Grade[] = [];
    while (rs.goToNextRow()) {
      list.push(Store.mapGrade(rs));
    }
    rs.close();
    return list;
  }

  static async insertGrade(g: Grade): Promise<number> {
    if (Store.mem) {
      const n: Grade = Store.copyGrade(g);
      n.id = Store.nextId();
      Store.mGrades.push(n);
      return n.id;
    }
    const vb: relationalStore.ValuesBucket = {
      name: g.name,
      credit: g.credit,
      score: g.score,
      type: g.type,
      term: g.term
    };
    return await Store.db().insert('grades', vb);
  }

  static async updateGrade(g: Grade): Promise<number> {
    if (Store.mem) {
      for (let i = 0; i < Store.mGrades.length; i++) {
        if (Store.mGrades[i].id === g.id) {
          Store.mGrades[i] = Store.copyGrade(g);
          return 1;
        }
      }
      return 0;
    }
    const vb: relationalStore.ValuesBucket = {
      name: g.name,
      credit: g.credit,
      score: g.score,
      type: g.type,
      term: g.term
    };
    const p: relationalStore.RdbPredicates = new relationalStore.RdbPredicates('grades');
    p.equalTo('id', g.id);
    return await Store.db().update(vb, p);
  }

  static async deleteGrade(id: number): Promise<number> {
    if (Store.mem) {
      for (let i = 0; i < Store.mGrades.length; i++) {
        if (Store.mGrades[i].id === id) {
          Store.mGrades.splice(i, 1);
          return 1;
        }
      }
      return 0;
    }
    const p: relationalStore.RdbPredicates = new relationalStore.RdbPredicates('grades');
    p.equalTo('id', id);
    return await Store.db().delete(p);
  }

  // ---------------- 记账 ----------------

  private static mapExpense(rs: relationalStore.ResultSet): Expense {
    const e: Expense = new Expense();
    e.id = rs.getLong(rs.getColumnIndex('id'));
    e.amount = rs.getDouble(rs.getColumnIndex('amount'));
    e.category = rs.getString(rs.getColumnIndex('category'));
    e.note = rs.getString(rs.getColumnIndex('note'));
    e.createdAt = rs.getLong(rs.getColumnIndex('createdAt'));
    return e;
  }

  static async expenses(): Promise<Expense[]> {
    if (Store.mem) {
      const list: Expense[] = [];
      for (let i = 0; i < Store.mExpenses.length; i++) {
        list.push(Store.copyExpense(Store.mExpenses[i]));
      }
      for (let i = 1; i < list.length; i++) {
        const cur: Expense = list[i];
        let j: number = i - 1;
        while (j >= 0 && list[j].createdAt < cur.createdAt) {
          list[j + 1] = list[j];
          j--;
        }
        list[j + 1] = cur;
      }
      return list;
    }
    const p: relationalStore.RdbPredicates = new relationalStore.RdbPredicates('expenses');
    p.orderByDesc('createdAt');
    const rs: relationalStore.ResultSet = await Store.db().query(p);
    const list: Expense[] = [];
    while (rs.goToNextRow()) {
      list.push(Store.mapExpense(rs));
    }
    rs.close();
    return list;
  }

  static async insertExpense(e: Expense): Promise<number> {
    if (Store.mem) {
      const n: Expense = Store.copyExpense(e);
      n.id = Store.nextId();
      Store.mExpenses.push(n);
      return n.id;
    }
    const vb: relationalStore.ValuesBucket = {
      amount: e.amount,
      category: e.category,
      note: e.note,
      createdAt: e.createdAt
    };
    return await Store.db().insert('expenses', vb);
  }

  static async deleteExpense(id: number): Promise<number> {
    if (Store.mem) {
      for (let i = 0; i < Store.mExpenses.length; i++) {
        if (Store.mExpenses[i].id === id) {
          Store.mExpenses.splice(i, 1);
          return 1;
        }
      }
      return 0;
    }
    const p: relationalStore.RdbPredicates = new relationalStore.RdbPredicates('expenses');
    p.equalTo('id', id);
    return await Store.db().delete(p);
  }

  // ---------------- 数据维护 ----------------

  static async clearAll(): Promise<void> {
    if (Store.mem) {
      Store.mCourses = [];
      Store.mTasks = [];
      Store.mItems = [];
      Store.mGrades = [];
      Store.mExpenses = [];
      return;
    }
    const db: relationalStore.RdbStore = Store.db();
    await db.executeSql('DELETE FROM courses');
    await db.executeSql('DELETE FROM tasks');
    await db.executeSql('DELETE FROM items');
    await db.executeSql('DELETE FROM grades');
    await db.executeSql('DELETE FROM expenses');
  }

  // ---------------- 示例数据 ----------------

  private static async seedIfEmpty(): Promise<void> {
    const list: Course[] = await Store.courses();
    if (list.length > 0) {
      return;
    }
    const now: number = Date.now();
    const day: number = 86400000;

    await Store.insertSeedCourses();

    const seedTasks: TaskItem[] = [
      Store.newTask('数值计算方法：三次样条插值编程作业', '实现自然边界与 clamped 边界两种三次样条，对比龙格现象', '数值计算方法', now + day, 2, 0),
      Store.newTask('操作系统原理实验报告：进程调度', '对比 FCFS、SJF 与时间片轮转的平均周转时间', '操作系统原理', now + day * 2, 1, 0),
      Store.newTask('机器学习课程项目：分类模型对比', '在同一数据集上对比逻辑回归、SVM 与随机森林，提交报告与代码', '机器学习', now + day * 4, 2, 0),
      Store.newTask('数据库系统实验：索引与查询优化', '为教务库建立合适索引，用 EXPLAIN 分析执行计划', '数据库系统', now + day * 5, 1, 0),
      Store.newTask('计算机网络实验：Wireshark 抓包分析', '抓取一次 TCP 三次握手与四次挥手并标注序号变化', '计算机网络', now + day * 7, 1, 0),
      Store.newTask('数字信号处理实验：DFT 与 FFT 的实现', '用 FFT 加速卷积并与直接卷积结果比对', '数字信号处理', now - day, 0, 1)
    ];
    for (let i = 0; i < seedTasks.length; i++) {
      await Store.insertTask(seedTasks[i]);
    }

    const seedItems: CampusItem[] = [
      Store.newItem(0, '考研数学全套资料', '张宇 18 讲 + 1000 题，九成新，无笔记', 30, '微信 xiaoyu_2024', '图书', now - day),
      Store.newItem(0, '宿舍小冰箱', '45L，用了一年，制冷正常，自提', 120, 'QQ 12345678', '电器', now - day * 2),
      Store.newItem(0, '捷安特自行车', '骑了两年，刚换刹车皮，送车锁', 200, '电话 138****1234', '交通', now - day * 3),
      Store.newItem(0, '罗技无线鼠标', 'M330 静音款，几乎全新', 45, '微信 mouse_lover', '数码', now - day * 4),
      Store.newItem(1, '丢失校园卡', '周四中午在二饭附近丢的，卡号尾号 3721', 0, '微信 siyu_2024', '证件', now - day),
      Store.newItem(1, '丢失蓝色雨伞', '图书馆三楼自习区，伞柄有挂绳', 0, 'QQ 87654321', '日用品', now - day * 2),
      Store.newItem(2, '招领：一副耳机', '在 A301 捡到白色无线耳机，请描述特征认领', 0, '交至教学楼值班室', '数码', now - day),
      Store.newItem(2, '招领：学生证', '捡到学生证一张，姓名首字「李」', 0, '微信 finder_001', '证件', now - day * 3)
    ];
    for (let i = 0; i < seedItems.length; i++) {
      await Store.insertItem(seedItems[i]);
    }

    const seedGrades: Grade[] = [
      Store.newGrade('机器学习', 3, 92, 0, '2026 秋'),
      Store.newGrade('操作系统原理', 3, 88, 0, '2026 秋'),
      Store.newGrade('数据库系统', 3, 90, 0, '2026 秋'),
      Store.newGrade('计算机网络', 3, 87, 0, '2026 秋'),
      Store.newGrade('数值计算方法', 2, 91, 0, '2026 秋'),
      Store.newGrade('操作系统原理实验', 1, 93, 0, '2026 秋')
    ];
    for (let i = 0; i < seedGrades.length; i++) {
      await Store.insertGrade(seedGrades[i]);
    }

    const seedExpenses: Expense[] = [
      Store.newExpense(12.5, '餐饮', '一饭 午餐', now - 3600000),
      Store.newExpense(18, '餐饮', '图书馆咖啡', now - 7200000),
      Store.newExpense(6, '学习', '打印实验报告', now - day),
      Store.newExpense(4, '交通', '地铁', now - day),
      Store.newExpense(45, '娱乐', '电影票', now - day * 2),
      Store.newExpense(88, '购物', '运动鞋', now - day * 3)
    ];
    for (let i = 0; i < seedExpenses.length; i++) {
      await Store.insertExpense(seedExpenses[i]);
    }
  }

  /**
   * 2026 秋真实课表
   * 前 13 条来自教务系统选课列表（课程名 / 教师 / 学分 / 课程号 / 精确周次），
   * 后 7 条来自周课表截图（1-17 周，教师与课程号未显示，可自行补充）。
   * 同一门课在不同周次段拆成多条，课表会按当前周次自动过滤。
   * 注：「劳动教育」按要求不加入课表。
   */
  private static async insertSeedCourses(): Promise<void> {
    const seedCourses: Course[] = [
      // 数值计算方法 · AI213 · 2 学分 · 考试 · 朱炬波
      Store.newCourse('数值计算方法', '朱炬波', '教学大楼珠海 F205', 1, 3, 4, 1, 8, 0, 'AI213 · 2学分 · 考试 · 202611791'),
      Store.newCourse('数值计算方法', '朱炬波', '教学大楼珠海 F205', 1, 3, 4, 10, 17, 0, 'AI213 · 2学分 · 考试 · 202611791'),
      // 操作系统原理 · AI321 · 3 学分 · 考试 · 牛群
      Store.newCourse('操作系统原理', '牛群', '教学大楼珠海 F305', 1, 1, 2, 1, 8, 1, 'AI321 · 3学分 · 考试 · 202611811'),
      Store.newCourse('操作系统原理', '牛群', '教学大楼珠海 F305', 3, 5, 6, 1, 8, 1, 'AI321 · 3学分 · 考试 · 202611811'),
      Store.newCourse('操作系统原理', '牛群', '教学大楼珠海 F305', 3, 5, 6, 10, 17, 1, 'AI321 · 3学分 · 考试 · 202611811'),
      // 操作系统原理实验 · AI222 · 1 学分 · 考查 · 牛群
      Store.newCourse('操作系统原理实验', '牛群', '教学大楼珠海 A306', 2, 9, 10, 1, 8, 2, 'AI222 · 1学分 · 考查 · 202611813'),
      Store.newCourse('操作系统原理实验', '牛群', '教学大楼珠海 A306', 2, 9, 10, 10, 17, 2, 'AI222 · 1学分 · 考查 · 202611813'),
      // 数据库系统 · AI323 · 3 学分 · 考试 · 郑立彬
      Store.newCourse('数据库系统', '郑立彬', '教学大楼珠海 F305', 2, 5, 6, 1, 8, 3, 'AI323 · 3学分 · 考试 · 202611861'),
      Store.newCourse('数据库系统', '郑立彬', '教学大楼珠海 F305', 4, 5, 6, 1, 8, 3, 'AI323 · 3学分 · 考试 · 202611861'),
      Store.newCourse('数据库系统', '郑立彬', '教学大楼珠海 F305', 4, 5, 6, 10, 17, 3, 'AI323 · 3学分 · 考试 · 202611861'),
      // 计算机网络 · AI214 · 3 学分 · 考试 · 陈泽丰
      Store.newCourse('计算机网络', '陈泽丰', '教学大楼珠海 F205', 2, 7, 8, 1, 8, 4, 'AI214 · 3学分 · 考试 · 202611751'),
      Store.newCourse('计算机网络', '陈泽丰', '教学大楼珠海 F205', 4, 7, 8, 1, 8, 4, 'AI214 · 3学分 · 考试 · 202611751'),
      Store.newCourse('计算机网络', '陈泽丰', '教学大楼珠海 F205', 4, 7, 8, 10, 17, 4, 'AI214 · 3学分 · 考试 · 202611751'),
      // 以下来自周课表截图（周次按 1-17 周预置）
      Store.newCourse('数字信号处理', '', '教学大楼珠海 D207', 1, 5, 6, 1, 17, 5, ''),
      Store.newCourse('数字信号处理实验', '', '教学大楼珠海 A310', 1, 7, 8, 1, 17, 6, ''),
      Store.newCourse('数据库系统实验', '', '珠海校区公共实验大楼', 2, 7, 8, 1, 17, 7, ''),
      Store.newCourse('机器学习', '', '教学大楼珠海 F205', 3, 7, 8, 1, 17, 0, ''),
      Store.newCourse('机器学习实验', '刘威', '教学大楼珠海 A309', 3, 9, 10, 1, 17, 1, ''),
      Store.newCourse('数据库系统实验', '', '珠海校区公共实验大楼', 4, 9, 10, 1, 17, 2, ''),
      Store.newCourse('计算机网络实验', '', '公共实验大楼 A420', 5, 1, 2, 1, 17, 3, '')
    ];
    for (let i = 0; i < seedCourses.length; i++) {
      await Store.insertCourse(seedCourses[i]);
    }
  }

  private static newCourse(name: string, teacher: string, location: string, day: number,
    startSlot: number, endSlot: number, weekStart: number, weekEnd: number, color: number, note: string): Course {
    const c: Course = new Course();
    c.name = name;
    c.teacher = teacher;
    c.location = location;
    c.day = day;
    c.startSlot = startSlot;
    c.endSlot = endSlot;
    c.weekStart = weekStart;
    c.weekEnd = weekEnd;
    c.parity = 0;
    c.color = color;
    c.note = note;
    return c;
  }

  private static newTask(title: string, detail: string, courseName: string, dueAt: number,
    priority: number, done: number): TaskItem {
    const t: TaskItem = new TaskItem();
    t.title = title;
    t.detail = detail;
    t.courseName = courseName;
    t.dueAt = dueAt;
    t.priority = priority;
    t.done = done;
    t.createdAt = Date.now();
    return t;
  }

  private static newItem(kind: number, title: string, desc: string, price: number,
    contact: string, category: string, createdAt: number): CampusItem {
    const it: CampusItem = new CampusItem();
    it.kind = kind;
    it.title = title;
    it.desc = desc;
    it.price = price;
    it.contact = contact;
    it.category = category;
    it.imagePath = '';
    it.status = 0;
    it.createdAt = createdAt;
    return it;
  }

  private static newGrade(name: string, credit: number, score: number, type: number, term: string): Grade {
    const g: Grade = new Grade();
    g.name = name;
    g.credit = credit;
    g.score = score;
    g.type = type;
    g.term = term;
    return g;
  }

  private static newExpense(amount: number, category: string, note: string, createdAt: number): Expense {
    const e: Expense = new Expense();
    e.amount = amount;
    e.category = category;
    e.note = note;
    e.createdAt = createdAt;
    return e;
  }
}