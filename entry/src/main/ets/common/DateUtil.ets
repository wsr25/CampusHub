/** 日期与时间工具 */

export function pad2(n: number): string {
  return n < 10 ? '0' + n : '' + n;
}

export function startOfDay(ts: number): number {
  const d: Date = new Date(ts);
  d.setHours(0, 0, 0, 0);
  return d.getTime();
}

export function formatDateCN(ts: number): string {
  const d: Date = new Date(ts);
  return (d.getMonth() + 1) + '月' + d.getDate() + '日';
}

export function formatFullDate(ts: number): string {
  const d: Date = new Date(ts);
  return d.getFullYear() + '年' + (d.getMonth() + 1) + '月' + d.getDate() + '日';
}

export function weekdayCN(day: number): string {
  const names: string[] = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
  let i: number = day - 1;
  if (i < 0 || i > 6) {
    i = 0;
  }
  return names[i];
}

/** 1=周一 ... 7=周日 */
export function dayOfWeek(ts: number): number {
  const d: Date = new Date(ts);
  const w: number = d.getDay();
  return w === 0 ? 7 : w;
}

export function formatHM(ts: number): string {
  const d: Date = new Date(ts);
  return pad2(d.getHours()) + ':' + pad2(d.getMinutes());
}

export function formatMDHM(ts: number): string {
  const d: Date = new Date(ts);
  return (d.getMonth() + 1) + '/' + d.getDate() + ' ' + pad2(d.getHours()) + ':' + pad2(d.getMinutes());
}

/** 教学周：距离开学日期的周数（从 1 开始） */
export function termWeek(termStart: number, now: number): number {
  const diff: number = startOfDay(now) - startOfDay(termStart);
  const days: number = Math.floor(diff / 86400000);
  if (days < 0) {
    return 0;
  }
  return Math.floor(days / 7) + 1;
}

/** 距截止时间的自然语言描述 */
export function deadlineText(due: number, now: number): string {
  const diff: number = due - now;
  if (diff < 0) {
    const overdueDays: number = Math.floor(-diff / 86400000);
    if (overdueDays >= 1) {
      return '已逾期 ' + overdueDays + ' 天';
    }
    const h: number = Math.floor(-diff / 3600000);
    return h <= 0 ? '已逾期' : '已逾期 ' + h + ' 小时';
  }
  const days: number = Math.floor(diff / 86400000);
  if (days >= 1) {
    return '剩 ' + days + ' 天';
  }
  const hours: number = Math.floor(diff / 3600000);
  if (hours >= 1) {
    return '剩 ' + hours + ' 小时';
  }
  const mins: number = Math.floor(diff / 60000);
  return '剩 ' + (mins < 1 ? 1 : mins) + ' 分钟';
}

export function money(n: number): string {
  return '¥' + n.toFixed(2);
}

export function round1(n: number): string {
  return (Math.round(n * 10) / 10).toFixed(1);
}

/** 相对时间：刚刚 / x 分钟前 / x 小时前 / 昨天 / M月D日 */
export function timeAgo(ts: number, now: number): string {
  const diff: number = now - ts;
  if (diff < 60000) {
    return '刚刚';
  }
  if (diff < 3600000) {
    return Math.floor(diff / 60000) + ' 分钟前';
  }
  if (diff < 86400000) {
    return Math.floor(diff / 3600000) + ' 小时前';
  }
  if (diff < 172800000) {
    return '昨天';
  }
  const d: Date = new Date(ts);
  return (d.getMonth() + 1) + '月' + d.getDate() + '日';
}
