import { common } from '@kit.AbilityKit';

/** 全局持有 UIAbilityContext，供数据层使用 */
export class AppCtx {
  static ctx: common.UIAbilityContext | undefined = undefined;

  static get(): common.UIAbilityContext {
    return AppCtx.ctx as common.UIAbilityContext;
  }
}
