import { CampusItem } from '../model/Models';

/**
 * 编辑页参数总线 + 数据刷新信号
 * 用模块级单例传递页面参数，避免 router 参数的无类型转换
 */
export class EditBus {
  /** 0 表示新建 */
  static courseId: number = 0;
  static taskId: number = 0;
  static itemId: number = 0;
  /** 校园物品类型：0 二手 1 失物 2 招领 */
  static itemKind: number = 0;
  /** 集市编辑页待编辑的条目（本机或云端） */
  static item: CampusItem | undefined = undefined;
  /** 集市详情页正在查看的条目 */
  static detailItem: CampusItem | undefined = undefined;

  static resetCourse(): void {
    EditBus.courseId = 0;
  }

  static resetTask(): void {
    EditBus.taskId = 0;
  }

  static resetItem(kind: number): void {
    EditBus.itemId = 0;
    EditBus.item = undefined;
    EditBus.itemKind = kind;
  }
}

/** 任何增删改后调用，通知各页面重新加载 */
export function bumpData(): void {
  const v: number = AppStorage.get<number>('dataVersion') ?? 0;
  AppStorage.setOrCreate<number>('dataVersion', v + 1);
}
