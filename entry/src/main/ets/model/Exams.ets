import { SLOT_START, SLOT_END } from '../common/Slot';

/** 结课考试安排（来自教务系统课程列表中的「结课考试」信息） */
export class Exam {
  /** 课程名 */
  course: string = '';
  /** 教务课程代码，如 AI213 */
  code: string = '';
  /** 选课课号，如 202611791 */
  courseNo: string = '';
  credit: number = 0;
  teacher: string = '';
  /** 考核方式：考试 / 考查 */
  method: string = '';
  /** 考试开始 / 结束时间（毫秒时间戳） */
  startAt: number = 0;
  endAt: number = 0;
  startSlot: number = 0;
  endSlot: number = 0;
  /** 考场（教务未公布时为空串） */
  room: string = '';
  note: string = '';
}

function slotTs(year: number, month: number, day: number, slot: number, end: boolean): number {
  const src: string[] = end ? SLOT_END : SLOT_START;
  const hm: string = src[slot - 1];
  const p: string[] = hm.split(':');
  return new Date(year, month - 1, day, Number(p[0]), Number(p[1]), 0).getTime();
}

function mkExam(course: string, code: string, courseNo: string, credit: number, teacher: string,
  year: number, month: number, day: number, startSlot: number, endSlot: number, note: string): Exam {
  const e: Exam = new Exam();
  e.course = course;
  e.code = code;
  e.courseNo = courseNo;
  e.credit = credit;
  e.teacher = teacher;
  e.method = '考试';
  e.startSlot = startSlot;
  e.endSlot = endSlot;
  e.startAt = slotTs(year, month, day, startSlot, false);
  e.endAt = slotTs(year, month, day, endSlot, true);
  e.room = '';
  e.note = note;
  return e;
}

/** 4 门考试课的结课考试，按考试时间升序排列；「操作系统原理实验」为考查课，不设结课考试 */
export const EXAMS: Exam[] = [
  mkExam('数值计算方法', 'AI213', '202611791', 2, '朱炬波', 2027, 1, 4, 5, 7, '结课考试'),
  mkExam('数据库系统', 'AI323', '202611861', 3, '郑立彬', 2027, 1, 7, 5, 7, '结课考试'),
  mkExam('计算机网络', 'AI214', '202611751', 3, '陈泽丰', 2027, 1, 9, 5, 7, '结课考试'),
  mkExam('操作系统原理', 'AI321', '202611811', 3, '牛群', 2027, 1, 12, 2, 4, '结课考试')
];

/** 按考试开始时间升序返回一份拷贝 */
export function sortedExams(): Exam[] {
  const list: Exam[] = EXAMS.slice();
  list.sort((a: Exam, b: Exam) => a.startAt - b.startAt);
  return list;
}