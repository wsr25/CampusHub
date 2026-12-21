import { http } from '@kit.NetworkKit';
import fs from '@ohos.file.fs';
import { CampusItem } from '../model/Models';

/** 服务端返回的评论 */
export interface RemoteComment {
  id: string;
  author: string;
  authorId: string;
  text: string;
  createdAt: number;
}

/** 服务端返回的集市条目 */
export interface RemoteItem {
  id: string;
  kind: number;
  title: string;
  desc: string;
  price: number;
  contact: string;
  category: string;
  image: string;
  status: number;
  author: string;
  authorId: string;
  likes: number;
  liked: boolean;
  comments: RemoteComment[];
  createdAt: number;
  updatedAt: number;
}

export interface ItemsResp {
  items: RemoteItem[];
  online: number;
  serverTime: number;
}

export interface ItemResp {
  item: RemoteItem;
}

export interface HealthResp {
  ok: boolean;
  name: string;
  online: number;
  total: number;
  serverTime: number;
}

export interface LikeResp {
  likes: number;
  liked: boolean;
}

export interface UploadResp {
  url: string;
}

export interface OkResp {
  ok: boolean;
}

interface ItemPayload {
  kind: number;
  title: string;
  desc: string;
  price: number;
  contact: string;
  category: string;
  image: string;
  status: number;
  author: string;
  authorId: string;
}

interface DevicePayload {
  deviceId: string;
}

interface CommentPayload {
  author: string;
  authorId: string;
  text: string;
}

/**
 * 校园集市实时服务的 HTTP 客户端（基于 @kit.NetworkKit）
 * 服务端代码见项目根目录 server/server.mjs
 */
export class MarketApi {
  /** 规整服务器地址：去空格、补 http://、去末尾斜杠；空串返回空 */
  static normalizeBase(base: string): string {
    let s: string = base.trim();
    if (s.length === 0) {
      return '';
    }
    if (!s.startsWith('http://') && !s.startsWith('https://')) {
      s = 'http://' + s;
    }
    while (s.endsWith('/')) {
      s = s.substring(0, s.length - 1);
    }
    return s;
  }

  /** 把服务端返回的相对图片路径拼成完整地址 */
  static imageSrc(base: string, image: string): string {
    if (image.length === 0) {
      return '';
    }
    if (image.startsWith('http://') || image.startsWith('https://')) {
      return image;
    }
    return MarketApi.normalizeBase(base) + image;
  }

  private static async send(url: string, method: http.RequestMethod, body: string,
    contentType: string): Promise<string> {
    const req: http.HttpRequest = http.createHttp();
    try {
      const opt: http.HttpRequestOptions = {
        method: method,
        header: { 'Content-Type': contentType },
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: 4000,
        readTimeout: 8000
      };
      if (body.length > 0) {
        opt.extraData = body;
      }
      const res: http.HttpResponse = await req.request(url, opt);
      const raw: string | Object | ArrayBuffer = res.result;
      const text: string = typeof raw === 'string' ? raw : '';
      if (res.responseCode >= 200 && res.responseCode < 300) {
        return text;
      }
      throw new Error('HTTP ' + res.responseCode);
    } finally {
      req.destroy();
    }
  }

  private static async sendBytes(url: string, buf: ArrayBuffer, contentType: string): Promise<string> {
    const req: http.HttpRequest = http.createHttp();
    try {
      const opt: http.HttpRequestOptions = {
        method: http.RequestMethod.POST,
        header: { 'Content-Type': contentType },
        extraData: buf,
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: 5000,
        readTimeout: 20000
      };
      const res: http.HttpResponse = await req.request(url, opt);
      const raw: string | Object | ArrayBuffer = res.result;
      const text: string = typeof raw === 'string' ? raw : '';
      if (res.responseCode >= 200 && res.responseCode < 300) {
        return text;
      }
      throw new Error('HTTP ' + res.responseCode);
    } finally {
      req.destroy();
    }
  }

  static async health(base: string): Promise<HealthResp> {
    const b: string = MarketApi.normalizeBase(base);
    const text: string = await MarketApi.send(b + '/api/health', http.RequestMethod.GET, '', 'application/json');
    return JSON.parse(text) as HealthResp;
  }

  static async list(base: string, deviceId: string): Promise<ItemsResp> {
    const b: string = MarketApi.normalizeBase(base);
    const text: string = await MarketApi.send(b + '/api/items?deviceId=' + deviceId,
      http.RequestMethod.GET, '', 'application/json');
    return JSON.parse(text) as ItemsResp;
  }

  static async get(base: string, id: string, deviceId: string): Promise<ItemResp> {
    const b: string = MarketApi.normalizeBase(base);
    const text: string = await MarketApi.send(b + '/api/items/' + id + '?deviceId=' + deviceId,
      http.RequestMethod.GET, '', 'application/json');
    return JSON.parse(text) as ItemResp;
  }

  private static payloadOf(it: CampusItem, authorId: string): ItemPayload {
    const p: ItemPayload = {
      kind: it.kind,
      title: it.title,
      desc: it.desc,
      price: it.price,
      contact: it.contact,
      category: it.category,
      image: it.imageUrl,
      status: it.status,
      author: it.author,
      authorId: authorId
    };
    return p;
  }

  static async create(base: string, it: CampusItem, authorId: string): Promise<ItemResp> {
    const b: string = MarketApi.normalizeBase(base);
    const body: string = JSON.stringify(MarketApi.payloadOf(it, authorId));
    const text: string = await MarketApi.send(b + '/api/items', http.RequestMethod.POST, body,
      'application/json');
    return JSON.parse(text) as ItemResp;
  }

  static async update(base: string, it: CampusItem, authorId: string): Promise<ItemResp> {
    const b: string = MarketApi.normalizeBase(base);
    const body: string = JSON.stringify(MarketApi.payloadOf(it, authorId));
    const text: string = await MarketApi.send(b + '/api/items/' + it.remoteId, http.RequestMethod.PUT,
      body, 'application/json');
    return JSON.parse(text) as ItemResp;
  }

  static async remove(base: string, id: string, deviceId: string): Promise<OkResp> {
    const b: string = MarketApi.normalizeBase(base);
    const text: string = await MarketApi.send(b + '/api/items/' + id + '?deviceId=' + deviceId,
      http.RequestMethod.DELETE, '', 'application/json');
    return JSON.parse(text) as OkResp;
  }

  static async like(base: string, id: string, deviceId: string): Promise<LikeResp> {
    const b: string = MarketApi.normalizeBase(base);
    const payload: DevicePayload = { deviceId: deviceId };
    const text: string = await MarketApi.send(b + '/api/items/' + id + '/like',
      http.RequestMethod.POST, JSON.stringify(payload), 'application/json');
    return JSON.parse(text) as LikeResp;
  }

  static async comment(base: string, id: string, author: string, authorId: string,
    text: string): Promise<ItemResp> {
    const b: string = MarketApi.normalizeBase(base);
    const payload: CommentPayload = { author: author, authorId: authorId, text: text };
    const res: string = await MarketApi.send(b + '/api/items/' + id + '/comments',
      http.RequestMethod.POST, JSON.stringify(payload), 'application/json');
    return JSON.parse(res) as ItemResp;
  }

  /**
   * 上传本机图片到集市服务，返回服务端图片地址（相对路径）。
   * 失败时返回 fallback（通常是空串），由调用方决定是否继续发布。
   */
  static async upload(base: string, filePath: string, fallback: string): Promise<string> {
    let opened: fs.File | undefined = undefined;
    try {
      const stat: fs.Stat = fs.statSync(filePath);
      if (stat.size <= 0) {
        return fallback;
      }
      opened = fs.openSync(filePath, fs.OpenMode.READ_ONLY);
      const buf: ArrayBuffer = new ArrayBuffer(stat.size);
      fs.readSync(opened.fd, buf);
      fs.closeSync(opened);
      opened = undefined;

      let ext: string = 'jpg';
      const dot: number = filePath.lastIndexOf('.');
      if (dot >= 0) {
        const e: string = filePath.substring(dot + 1).toLowerCase();
        if (e === 'png' || e === 'jpg' || e === 'jpeg' || e === 'webp' || e === 'gif') {
          ext = e;
        }
      }
      let ctype: string = 'image/jpeg';
      if (ext === 'png') {
        ctype = 'image/png';
      } else if (ext === 'gif') {
        ctype = 'image/gif';
      } else if (ext === 'webp') {
        ctype = 'image/webp';
      }

      const b: string = MarketApi.normalizeBase(base);
      const text: string = await MarketApi.sendBytes(b + '/api/upload?ext=' + ext, buf, ctype);
      const resp: UploadResp = JSON.parse(text) as UploadResp;
      return resp.url.length > 0 ? resp.url : fallback;
    } catch (err) {
      return fallback;
    } finally {
      if (opened !== undefined) {
        try {
          fs.closeSync(opened);
        } catch (e) {
          // ignore
        }
      }
    }
  }

  /** 服务端条目 -> 界面使用的 CampusItem */
  static toCampus(ri: RemoteItem): CampusItem {
    const it: CampusItem = new CampusItem();
    it.id = 0;
    it.remoteId = ri.id;
    it.kind = ri.kind;
    it.title = ri.title;
    it.desc = ri.desc;
    it.price = ri.price;
    it.contact = ri.contact;
    it.category = ri.category;
    it.imageUrl = ri.image;
    it.status = ri.status;
    it.author = ri.author;
    it.authorId = ri.authorId;
    it.likes = ri.likes;
    it.liked = ri.liked;
    it.commentsCount = ri.comments !== undefined && ri.comments !== null ? ri.comments.length : 0;
    it.createdAt = ri.createdAt;
    it.updatedAt = ri.updatedAt;
    it.fromServer = true;
    return it;
  }

  static toCampusList(list: RemoteItem[]): CampusItem[] {
    const out: CampusItem[] = [];
    for (let i = 0; i < list.length; i++) {
      out.push(MarketApi.toCampus(list[i]));
    }
    return out;
  }
}