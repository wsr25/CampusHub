/** 数据模型 */

/** 课程 */
export class Course {
  id: number = 0;
  name: string = '';
  teacher: string = '';
  location: string = '';
  /** 1=周一 ... 7=周日 */
  day: number = 1;
  /** 1-12 节 */
  startSlot: number = 1;
  endSlot: number = 2;
  weekStart: number = 1;
  weekEnd: number = 16;
  /** 0=每周 1=单周 2=双周 */
  parity: number = 0;
  color: number = 0;
  note: string = '';
}

/** 作业 / DDL */
export class TaskItem {
  id: number = 0;
  title: string = '';
  detail: string = '';
  courseName: string = '';
  dueAt: number = 0;
  /** 0=低 1=中 2=高 */
  priority: number = 1;
  done: number = 0;
  createdAt: number = 0;
}

/** 校园集市内容：二手 / 失物 / 招领 */
export class CampusItem {
  /** 本机数据库自增 id（云端内容为 0） */
  id: number = 0;
  /** 0=二手 1=失物 2=招领 */
  kind: number = 0;
  title: string = '';
  desc: string = '';
  price: number = 0;
  contact: string = '';
  /** 本机图片沙箱路径（离线本机发布时使用） */
  imagePath: string = '';
  category: string = '';
  status: number = 0;
  createdAt: number = 0;

  // ---------- 云端同步字段（校园集市实时服务） ----------
  /** 服务端条目 id，空字符串表示仅存本机 */
  remoteId: string = '';
  /** 发布者昵称 */
  author: string = '';
  /** 发布者设备 id，与当前设备相同即「我的发布」 */
  authorId: string = '';
  likes: number = 0;
  liked: boolean = false;
  commentsCount: number = 0;
  /** 服务端图片地址（相对 /uploads/xxx.jpg 或完整 URL） */
  imageUrl: string = '';
  updatedAt: number = 0;
  /** 是否来自服务端 */
  fromServer: boolean = false;
}

/** 集市分类 */
export const ITEM_CATEGORIES: string[] = ['图书', '电器', '数码', '交通', '日用品', '证件', '其他'];

/** 成绩 */
export class Grade {
  id: number = 0;
  name: string = '';
  credit: number = 0;
  score: number = 0;
  /** 0=必修 1=选修 */
  type: number = 0;
  term: string = '';
}

/** 记账 */
export class Expense {
  id: number = 0;
  amount: number = 0;
  category: string = '餐饮';
  note: string = '';
  createdAt: number = 0;
}

/** 空教室 */
export class Room {
  name: string = '';
  building: string = '';
  capacity: number = 0;
  /** 占用的 星期*100+节次 集合 */
  busy: number[] = [];
}

export function priorityText(p: number): string {
  if (p === 2) {
    return '紧急';
  }
  if (p === 1) {
    return '普通';
  }
  return '低';
}

export function itemKindText(k: number): string {
  if (k === 1) {
    return '失物';
  }
  if (k === 2) {
    return '招领';
  }
  return '二手';
}

/** 百分制转绩点（4.0 制近似） */
export function scoreToPoint(score: number): number {
  if (score >= 90) {
    return 4.0;
  }
  if (score >= 85) {
    return 3.7;
  }
  if (score >= 82) {
    return 3.3;
  }
  if (score >= 78) {
    return 3.0;
  }
  if (score >= 75) {
    return 2.7;
  }
  if (score >= 72) {
    return 2.3;
  }
  if (score >= 68) {
    return 2.0;
  }
  if (score >= 64) {
    return 1.5;
  }
  if (score >= 60) {
    return 1.0;
  }
  return 0;
}
