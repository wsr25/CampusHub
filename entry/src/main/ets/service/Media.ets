import cameraPicker from '@ohos.multimedia.cameraPicker';
import camera from '@ohos.multimedia.camera';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import fs from '@ohos.file.fs';
import { AppCtx } from '../common/AppCtx';

/** 相机 / 相册取图并复制到应用沙箱 */
export class Media {
  static async takePhoto(): Promise<string> {
    const ctx = AppCtx.get();
    const profile: cameraPicker.PickerProfile = {
      cameraPosition: camera.CameraPosition.CAMERA_POSITION_BACK
    };
    const result: cameraPicker.PickerResult =
      await cameraPicker.pick(ctx, [cameraPicker.PickerMediaType.PHOTO], profile);
    if (result === undefined || result.resultUri === undefined || result.resultUri.length === 0) {
      return '';
    }
    return Media.copyToSandbox(result.resultUri, '.jpg');
  }

  static async pickOneImage(): Promise<string> {
    const options: photoAccessHelper.PhotoSelectOptions = new photoAccessHelper.PhotoSelectOptions();
    options.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
    options.maxSelectNumber = 1;
    const picker: photoAccessHelper.PhotoViewPicker = new photoAccessHelper.PhotoViewPicker();
    const result: photoAccessHelper.PhotoSelectResult = await picker.select(options);
    if (result.photoUris.length === 0) {
      return '';
    }
    return Media.copyToSandbox(result.photoUris[0], '.jpg');
  }

  static copyToSandbox(uri: string, ext: string): string {
    const ctx = AppCtx.get();
    const dir: string = ctx.filesDir + '/photos';
    try {
      fs.accessSync(dir);
    } catch (err) {
      fs.mkdirSync(dir);
    }
    const dst: string = dir + '/' + Date.now() + '_' + Math.floor(Math.random() * 10000) + ext;
    const srcFile: fs.File = fs.openSync(uri, fs.OpenMode.READ_ONLY);
    const dstFile: fs.File = fs.openSync(dst, fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE);
    fs.copyFileSync(srcFile.fd, dstFile.fd);
    fs.closeSync(srcFile);
    fs.closeSync(dstFile);
    return dst;
  }
}