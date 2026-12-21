/**
 * 校园通 · 视觉主题
 * 一套配色同时服务浅色/深色，主色可切换
 */

export class Palette {
  isDark: boolean = false;
  bg: string = '#F3F5F9';
  bgSoft: string = '#E9EDF5';
  card: string = '#FFFFFF';
  cardAlt: string = '#F7F8FC';
  text: string = '#131A26';
  sub: string = '#5C6A80';
  faint: string = '#93A0B4';
  line: string = '#E4E9F2';
  primary: string = '#3B6EF6';
  primarySoft: string = '#E6EDFF';
  onPrimary: string = '#FFFFFF';
  accent: string = '#7C5CFF';
  accentSoft: string = '#EFEAFF';
  warn: string = '#E08A2E';
  danger: string = '#DE4B4B';
  success: string = '#2FA36B';
}

export class AccentPreset {
  id: string = '';
  name: string = '';
  light: string = '#3B6EF6';
  lightSoft: string = '#E6EDFF';
  lightEnd: string = '#7C5CFF';
  dark: string = '#6C95FF';
  darkSoft: string = '#1D2A48';
  darkEnd: string = '#A48BFF';

  constructor(id: string, name: string, light: string, lightSoft: string, lightEnd: string,
    dark: string, darkSoft: string, darkEnd: string) {
    this.id = id;
    this.name = name;
    this.light = light;
    this.lightSoft = lightSoft;
    this.lightEnd = lightEnd;
    this.dark = dark;
    this.darkSoft = darkSoft;
    this.darkEnd = darkEnd;
  }
}

export const ACCENT_LIST: AccentPreset[] = [
  new AccentPreset('blue', '晴空蓝', '#3B6EF6', '#E6EDFF', '#6C8CFF', '#6C95FF', '#1D2A48', '#A48BFF'),
  new AccentPreset('violet', '晚霞紫', '#7C5CFF', '#EFEAFF', '#B06CFF', '#A48BFF', '#241D3F', '#D08BFF'),
  new AccentPreset('teal', '薄荷青', '#0E9E8E', '#DCF5F1', '#35C3A6', '#4FD3C2', '#123A36', '#7FE0B8'),
  new AccentPreset('amber', '银杏橙', '#C97316', '#FCEEDC', '#E8A33D', '#F0A65C', '#3A2A16', '#F5C877')
];

export function accentOf(id: string): AccentPreset {
  for (let i = 0; i < ACCENT_LIST.length; i++) {
    if (ACCENT_LIST[i].id === id) {
      return ACCENT_LIST[i];
    }
  }
  return ACCENT_LIST[0];
}

export function paletteOf(dark: boolean, accentId: string): Palette {
  const a: AccentPreset = accentOf(accentId);
  const p: Palette = new Palette();
  p.isDark = dark;
  if (dark) {
    p.bg = '#0A0E16';
    p.bgSoft = '#111726';
    p.card = '#151C2B';
    p.cardAlt = '#1B2334';
    p.text = '#E9EEF7';
    p.sub = '#9BA9BF';
    p.faint = '#6B7A91';
    p.line = '#232C3E';
    p.primary = a.dark;
    p.primarySoft = a.darkSoft;
    p.onPrimary = '#07101F';
    p.accent = '#A48BFF';
    p.accentSoft = '#241D3F';
    p.warn = '#E8A95E';
    p.danger = '#F0736B';
    p.success = '#4FC08D';
  } else {
    p.primary = a.light;
    p.primarySoft = a.lightSoft;
  }
  return p;
}

/** 课程色卡：按课程 index 取色 */
export const COURSE_COLORS: string[] = [
  '#3B6EF6', '#7C5CFF', '#0E9E8E', '#C97316',
  '#D9538A', '#2FA36B', '#4B7BEC', '#8C6D46'
];

export function courseColor(index: number): string {
  const i: number = Math.abs(index) % COURSE_COLORS.length;
  return COURSE_COLORS[i];
}

/** 间距与圆角 */
export const RADIUS_CARD: number = 16;
export const RADIUS_CHIP: number = 10;
export const PAGE_PAD: number = 16;

/** 主渐变的两端颜色 */
export function heroColors(dark: boolean, accentId: string): string[] {
  const a: AccentPreset = accentOf(accentId);
  if (dark) {
    return [a.dark, a.darkEnd];
  }
  return [a.light, a.lightEnd];
}

/** 卡片阴影层级 */
export function cardShadow(p: Palette, level: number): ShadowOptions {
  if (p.isDark) {
    const d: ShadowOptions = {
      radius: level >= 2 ? 26 : 16,
      color: level >= 2 ? '#66000000' : '#40000000',
      offsetX: 0,
      offsetY: level >= 2 ? 12 : 6
    };
    return d;
  }
  const s: ShadowOptions = {
    radius: level >= 2 ? 30 : 18,
    color: level >= 2 ? '#1F1B3A5C' : '#101B3A5C',
    offsetX: 0,
    offsetY: level >= 2 ? 14 : 6
  };
  return s;
}

/** 卡片描边 */
export function cardBorder(p: Palette): string {
  return p.isDark ? '#1FFFFFFF' : '#0F1B3A5C';
}

/** 给 #RRGGBB 叠加透明度，alpha 取 0-1 */
export function withAlpha(hex: string, alpha: number): string {
  let a: number = Math.round(alpha * 255);
  if (a < 0) {
    a = 0;
  }
  if (a > 255) {
    a = 255;
  }
  let s: string = a.toString(16).toUpperCase();
  if (s.length === 1) {
    s = '0' + s;
  }
  return '#' + s + hex.substring(1);
}
