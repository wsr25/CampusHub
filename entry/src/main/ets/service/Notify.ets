import notificationManager from '@ohos.notificationManager';
import { AppCtx } from '../common/AppCtx';

/** 本地通知 */
export class Notify {
  static async ensure(): Promise<boolean> {
    try {
      const enabled: boolean = await notificationManager.isNotificationEnabled();
      if (!enabled) {
        await notificationManager.requestEnableNotification(AppCtx.get());
      }
      return await notificationManager.isNotificationEnabled();
    } catch (err) {
      return false;
    }
  }

  static async publish(id: number, title: string, text: string): Promise<void> {
    const request: notificationManager.NotificationRequest = {
      id: id,
      content: {
        notificationContentType: notificationManager.ContentType.NOTIFICATION_CONTENT_BASIC_TEXT,
        normal: {
          title: title,
          text: text,
          additionalText: '校园通'
        }
      }
    };
    await notificationManager.publish(request);
  }
}