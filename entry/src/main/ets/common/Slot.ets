/** 作息时间表：1-12 节 */

export const SLOT_COUNT: number = 12;

export const SLOT_START: string[] = [
  '08:00', '08:55', '10:10', '11:05', '14:20', '15:15',
  '16:30', '17:25', '19:00', '19:55', '20:50', '21:45'
];

export const SLOT_END: string[] = [
  '08:45', '09:40', '10:55', '11:50', '15:05', '16:00',
  '17:15', '18:10', '19:45', '20:40', '21:35', '22:30'
];

export function slotRange(start: number, end: number): string {
  const s: number = Math.max(0, Math.min(SLOT_COUNT - 1, start - 1));
  const e: number = Math.max(0, Math.min(SLOT_COUNT - 1, end - 1));
  return SLOT_START[s] + '-' + SLOT_END[e];
}

/** 当前时间所处节次，返回 0 表示不在任何节次内 */
export function currentSlot(hour: number, minute: number): number {
  const now: number = hour * 60 + minute;
  for (let i = 0; i < SLOT_COUNT; i++) {
    const sp: string[] = SLOT_START[i].split(':');
    const ep: string[] = SLOT_END[i].split(':');
    const s: number = Number(sp[0]) * 60 + Number(sp[1]);
    const e: number = Number(ep[0]) * 60 + Number(ep[1]);
    if (now >= s && now <= e) {
      return i + 1;
    }
  }
  return 0;
}

export const SLOT_LABELS: string[] = [
  '第1节', '第2节', '第3节', '第4节', '第5节', '第6节',
  '第7节', '第8节', '第9节', '第10节', '第11节', '第12节'
];
