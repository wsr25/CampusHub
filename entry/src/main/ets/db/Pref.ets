import preferences from '@ohos.data.preferences';
import { AppCtx } from '../common/AppCtx';

/** 轻量设置存储（在偏好存储不可用的环境里自动降级为“读写默认值”，不抛异常） */
export class Pref {
  private static p: preferences.Preferences | undefined = undefined;

  static async init(): Promise<void> {
    if (Pref.p !== undefined) {
      return;
    }
    try {
      Pref.p = await preferences.getPreferences(AppCtx.get(), 'campushub_pref');
    } catch (err) {
      Pref.p = undefined;
    }
  }

  static isReady(): boolean {
    return Pref.p !== undefined;
  }

  private static get(): preferences.Preferences {
    return Pref.p as preferences.Preferences;
  }

  static async getString(key: string, def: string): Promise<string> {
    if (Pref.p === undefined) {
      return def;
    }
    try {
      const v: preferences.ValueType = await Pref.get().get(key, def);
      return typeof v === 'string' ? v : def;
    } catch (err) {
      return def;
    }
  }

  static async putString(key: string, value: string): Promise<void> {
    if (Pref.p === undefined) {
      return;
    }
    try {
      await Pref.get().put(key, value);
      await Pref.get().flush();
    } catch (err) {
    }
  }

  static async getNumber(key: string, def: number): Promise<number> {
    if (Pref.p === undefined) {
      return def;
    }
    try {
      const v: preferences.ValueType = await Pref.get().get(key, def);
      return typeof v === 'number' ? v : def;
    } catch (err) {
      return def;
    }
  }

  static async putNumber(key: string, value: number): Promise<void> {
    if (Pref.p === undefined) {
      return;
    }
    try {
      await Pref.get().put(key, value);
      await Pref.get().flush();
    } catch (err) {
    }
  }

  static async getBool(key: string, def: boolean): Promise<boolean> {
    if (Pref.p === undefined) {
      return def;
    }
    try {
      const v: preferences.ValueType = await Pref.get().get(key, def);
      return typeof v === 'boolean' ? v : def;
    } catch (err) {
      return def;
    }
  }

  static async putBool(key: string, value: boolean): Promise<void> {
    if (Pref.p === undefined) {
      return;
    }
    try {
      await Pref.get().put(key, value);
      await Pref.get().flush();
    } catch (err) {
    }
  }
}