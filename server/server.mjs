#!/usr/bin/env node
/**
 * 校园通 · 校园集市实时服务（零依赖，Node.js 18+）
 *
 * 启动：node server.mjs        （默认端口 8787）
 *      PORT=9000 node server.mjs
 *
 * 数据保存在同目录 data.json，上传的图片保存在同目录 uploads/
 * 浏览器打开 http://localhost:8787/ 即可用网页版以「另一位同学」的身份发布内容
 */
import http from 'node:http';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import crypto from 'node:crypto';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const PORT = Number(process.env.PORT || 8787);
const HOST = process.env.HOST || '0.0.0.0';
const DATA_FILE = path.join(__dirname, 'data.json');
const UPLOAD_DIR = path.join(__dirname, 'uploads');
const PUBLIC_DIR = path.join(__dirname, 'public');
const MAX_BODY = 20 * 1024 * 1024;

// ---------------------------------------------------------------- 数据层

const CATEGORIES = ['图书', '电器', '数码', '交通', '日用品', '证件', '其他'];
const KINDS = [0, 1, 2];
const onlineSeen = new Map(); // deviceId -> lastSeen(ms)

let store = { items: [] };

function now() {
  return Date.now();
}

function newId(prefix) {
  return prefix + crypto.randomUUID().replace(/-/g, '').slice(0, 12);
}

function seedData() {
  const t = now();
  const min = 60000;
  const hour = 3600000;
  const day = 86400000;
  const mk = (kind, title, desc, price, contact, category, author, createdAt, likedBy, comments) => ({
    id: newId('m'),
    kind,
    title,
    desc,
    price,
    contact,
    category,
    image: '',
    status: 0,
    author,
    authorId: 'seed',
    likedBy: likedBy || [],
    comments: comments || [],
    createdAt,
    updatedAt: createdAt
  });
  const cm = (author, text, createdAt) => ({
    id: newId('c'),
    author,
    authorId: 'seed',
    text,
    createdAt
  });

  store.items = [
    mk(0, '考研数学全套资料', '张宇 18 讲 + 1000 题，九成新，无笔记，可拆卖', 30, '微信 xiaoyu_2024', '图书',
      '陈同学 · 22 软件', t - 25 * min, ['s1', 's2', 's3', 's4', 's5', 's6']),
    mk(0, '宿舍小冰箱 45L', '用了一年，制冷正常，声音很小，需自提', 120, 'QQ 12345678', '电器',
      '林同学 · 23 电子', t - 2 * hour, ['s1', 's2', 's3']),
    mk(0, '捷安特自行车', '骑了两年，刚换刹车皮，送车锁', 200, '电话 138****1234', '交通',
      '阿杰', t - 5 * hour, ['s1', 's2', 's3', 's4', 's5', 's6', 's7', 's8', 's9']),
    mk(0, '罗技 M330 静音鼠标', '几乎全新，拆封用了两次，适合图书馆用', 45, '微信 mouse_lover', '数码',
      '小周', t - 1 * day, ['s1', 's2']),
    mk(0, '高等数学上下册（同济第七版）', '有少量铅笔批注，不影响阅读', 18, '微信 gaoshu_88', '图书',
      '李同学 · 23 数学', t - 1 * day - 3 * hour, ['s1', 's2', 's3', 's4']),
    mk(0, '手持小风扇 + 台灯', '毕业清仓，两件一起出，宿舍必备', 25, 'QQ 55667788', '日用品',
      '毕业的学长', t - 2 * day, ['s1']),
    mk(0, '机械键盘 87 键青轴', '手感很好，因为换了静音轴所以出', 90, '微信 kb_man', '数码',
      '王同学 · 22 计科', t - 3 * day, ['s1', 's2', 's3', 's4', 's5']),
    mk(0, '羽毛球拍一对', '碳素拍，送三个球，适合新手', 60, '微信 badminton_z', '其他',
      '小吴', t - 4 * day, []),

    mk(1, '丢失校园卡（尾号 3721）', '周四中午在二饭附近丢的，卡面贴了一个小猫贴纸', 0, '微信 siyu_2024', '证件',
      '王同学', t - 40 * min, ['s1'], [
        cm('陈同学', '我在二饭门口看到一张卡，已经交到一楼服务台了，去问问！', t - 18 * min),
        cm('小周', '也可以去一饭一楼的失物箱看看', t - 9 * min)
      ]),
    mk(1, '丢失蓝色雨伞', '图书馆三楼自习区，伞柄有挂绳，折叠款', 0, 'QQ 87654321', '日用品',
      '匿名同学', t - 1 * day, []),
    mk(1, '丢失 AirPods 左耳', '体育馆篮球场附近，耳机上有浅蓝色保护套', 0, '电话 139****6620', '数码',
      '小郑', t - 2 * day, ['s1']),

    mk(2, '招领：白色无线耳机', '在 A301 捡到，请描述特征认领', 0, '交至教学楼值班室', '数码',
      '教学楼值班室', t - 3 * hour, ['s1', 's2'], [
        cm('小吴', '是不是带充电盒的？白色，盒子侧面有一个小贴纸', t - 1 * hour)
      ]),
    mk(2, '招领：学生证一张', '捡到学生证一张，姓名首字「李」', 0, '微信 finder_001', '证件',
      '林同学', t - 2 * day, []),
    mk(2, '招领：黑色保温杯', '图书馆 4F 研讨间，杯底有字母 W', 0, '微信 library_4f', '日用品',
      '图书馆管理员', t - 5 * day, ['s1'])
  ];
  save();
}

function load() {
  try {
    if (fs.existsSync(DATA_FILE)) {
      const raw = fs.readFileSync(DATA_FILE, 'utf8');
      const parsed = JSON.parse(raw);
      if (parsed && Array.isArray(parsed.items)) {
        store = { items: parsed.items };
        return;
      }
    }
  } catch (err) {
    console.error('[market] 读取 data.json 失败，将重新生成种子数据：', err.message);
  }
  seedData();
}

function save() {
  try {
    const tmp = DATA_FILE + '.tmp';
    fs.writeFileSync(tmp, JSON.stringify(store, null, 2), 'utf8');
    fs.renameSync(tmp, DATA_FILE);
  } catch (err) {
    console.error('[market] 保存 data.json 失败：', err.message);
  }
}

function publicItem(it, deviceId) {
  const likedBy = Array.isArray(it.likedBy) ? it.likedBy : [];
  const comments = Array.isArray(it.comments) ? it.comments : [];
  return {
    id: it.id,
    kind: it.kind,
    title: it.title,
    desc: it.desc || '',
    price: Number(it.price) || 0,
    contact: it.contact || '',
    category: it.category || '其他',
    image: it.image || '',
    status: Number(it.status) || 0,
    author: it.author || '匿名同学',
    authorId: it.authorId || '',
    likes: likedBy.length,
    liked: !!deviceId && likedBy.includes(deviceId),
    comments: comments.map((c) => ({
      id: c.id,
      author: c.author || '匿名同学',
      authorId: c.authorId || '',
      text: c.text || '',
      createdAt: c.createdAt || 0
    })),
    createdAt: it.createdAt || 0,
    updatedAt: it.updatedAt || it.createdAt || 0
  };
}

function cleanupOnline() {
  const limit = now() - 15000;
  for (const [k, v] of onlineSeen) {
    if (v < limit) {
      onlineSeen.delete(k);
    }
  }
  return onlineSeen.size;
}

function touchOnline(req, deviceId) {
  const id = deviceId || req.headers['x-device-id'] || req.socket.remoteAddress || 'unknown';
  onlineSeen.set(String(id), now());
}

// ---------------------------------------------------------------- HTTP 工具

function cors(res) {
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'GET,POST,PUT,DELETE,OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type, X-Device-Id');
  res.setHeader('Cache-Control', 'no-store');
}

function sendJson(res, code, obj) {
  cors(res);
  res.writeHead(code, { 'Content-Type': 'application/json; charset=utf-8' });
  res.end(JSON.stringify(obj));
}

function readBody(req, limit = MAX_BODY) {
  return new Promise((resolve, reject) => {
    const chunks = [];
    let size = 0;
    req.on('data', (chunk) => {
      size += chunk.length;
      if (size > limit) {
        reject(new Error('BODY_TOO_LARGE'));
        req.destroy();
        return;
      }
      chunks.push(chunk);
    });
    req.on('end', () => resolve(Buffer.concat(chunks)));
    req.on('error', reject);
  });
}

async function readJson(req) {
  const buf = await readBody(req, 1024 * 1024);
  if (buf.length === 0) {
    return {};
  }
  try {
    const v = JSON.parse(buf.toString('utf8'));
    return v && typeof v === 'object' ? v : {};
  } catch (e) {
    return {};
  }
}

function cleanText(v, max) {
  if (typeof v !== 'string') {
    return '';
  }
  const s = v.trim();
  return s.length > max ? s.slice(0, max) : s;
}

function cleanKind(v) {
  const n = Number(v);
  return KINDS.includes(n) ? n : 0;
}

function cleanPrice(v) {
  const n = Number(v);
  if (!Number.isFinite(n) || n < 0) {
    return 0;
  }
  return Math.round(n * 100) / 100;
}

function mimeOf(file) {
  const ext = path.extname(file).toLowerCase();
  if (ext === '.png') return 'image/png';
  if (ext === '.gif') return 'image/gif';
  if (ext === '.webp') return 'image/webp';
  return 'image/jpeg';
}

// ---------------------------------------------------------------- 路由

async function handleApi(req, res, url) {
  const method = req.method || 'GET';
  const parts = url.pathname.split('/').filter((s) => s.length > 0); // ['api', ...]
  const query = url.searchParams;
  const deviceId = query.get('deviceId') || '';

  // GET /api/health
  if (parts.length === 2 && parts[1] === 'health' && method === 'GET') {
    touchOnline(req, deviceId);
    return sendJson(res, 200, {
      ok: true,
      name: 'campushub-market',
      online: cleanupOnline(),
      total: store.items.length,
      serverTime: now()
    });
  }

  // GET /api/items  /  POST /api/items
  if (parts.length === 2 && parts[1] === 'items') {
    if (method === 'GET') {
      touchOnline(req, deviceId);
      const kindParam = query.get('kind');
      let list = store.items;
      if (kindParam !== null && kindParam !== '') {
        const k = Number(kindParam);
        list = list.filter((it) => it.kind === k);
      }
      const items = list
        .slice()
        .sort((a, b) => (b.createdAt || 0) - (a.createdAt || 0))
        .map((it) => publicItem(it, deviceId));
      return sendJson(res, 200, { items, online: cleanupOnline(), serverTime: now() });
    }
    if (method === 'POST') {
      const body = await readJson(req);
      const title = cleanText(body.title, 60);
      if (!title) {
        return sendJson(res, 400, { error: 'TITLE_REQUIRED' });
      }
      const ts = now();
      const item = {
        id: newId('m'),
        kind: cleanKind(body.kind),
        title,
        desc: cleanText(body.desc, 500),
        price: cleanKind(body.kind) === 0 ? cleanPrice(body.price) : 0,
        contact: cleanText(body.contact, 80),
        category: CATEGORIES.includes(body.category) ? body.category : '其他',
        image: cleanText(body.image, 300),
        status: 0,
        author: cleanText(body.author, 24) || '匿名同学',
        authorId: cleanText(body.authorId, 64),
        likedBy: [],
        comments: [],
        createdAt: ts,
        updatedAt: ts
      };
      store.items.push(item);
      save();
      touchOnline(req, item.authorId);
      return sendJson(res, 200, { item: publicItem(item, item.authorId) });
    }
  }

  // /api/items/:id
  if (parts.length === 3 && parts[1] === 'items') {
    const id = decodeURIComponent(parts[2]);
    const idx = store.items.findIndex((it) => it.id === id);
    if (idx < 0) {
      return sendJson(res, 404, { error: 'NOT_FOUND' });
    }
    const item = store.items[idx];
    if (method === 'GET') {
      touchOnline(req, deviceId);
      return sendJson(res, 200, { item: publicItem(item, deviceId) });
    }
    if (method === 'PUT') {
      const body = await readJson(req);
      const authorId = cleanText(body.authorId, 64);
      if (item.authorId && authorId && item.authorId !== authorId) {
        return sendJson(res, 403, { error: 'NOT_OWNER' });
      }
      const title = cleanText(body.title, 60);
      if (title) {
        item.title = title;
      }
      if (body.desc !== undefined) item.desc = cleanText(body.desc, 500);
      if (body.contact !== undefined) item.contact = cleanText(body.contact, 80);
      if (body.category !== undefined && CATEGORIES.includes(body.category)) item.category = body.category;
      if (body.image !== undefined) item.image = cleanText(body.image, 300);
      if (body.kind !== undefined) item.kind = cleanKind(body.kind);
      if (body.price !== undefined) item.price = item.kind === 0 ? cleanPrice(body.price) : 0;
      if (body.status !== undefined) item.status = Number(body.status) === 1 ? 1 : 0;
      item.updatedAt = now();
      save();
      return sendJson(res, 200, { item: publicItem(item, authorId) });
    }
    if (method === 'DELETE') {
      const authorId = cleanText(query.get('deviceId') || req.headers['x-device-id'] || '', 64);
      if (item.authorId && authorId && item.authorId !== authorId) {
        return sendJson(res, 403, { error: 'NOT_OWNER' });
      }
      store.items.splice(idx, 1);
      save();
      return sendJson(res, 200, { ok: true });
    }
  }

  // POST /api/items/:id/like
  if (parts.length === 4 && parts[1] === 'items' && parts[3] === 'like' && method === 'POST') {
    const id = decodeURIComponent(parts[2]);
    const item = store.items.find((it) => it.id === id);
    if (!item) {
      return sendJson(res, 404, { error: 'NOT_FOUND' });
    }
    const body = await readJson(req);
    const who = cleanText(body.deviceId, 64) || 'guest';
    if (!Array.isArray(item.likedBy)) item.likedBy = [];
    const at = item.likedBy.indexOf(who);
    let liked = false;
    if (at >= 0) {
      item.likedBy.splice(at, 1);
    } else {
      item.likedBy.push(who);
      liked = true;
    }
    item.updatedAt = now();
    save();
    return sendJson(res, 200, { likes: item.likedBy.length, liked });
  }

  // POST /api/items/:id/comments
  if (parts.length === 4 && parts[1] === 'items' && parts[3] === 'comments' && method === 'POST') {
    const id = decodeURIComponent(parts[2]);
    const item = store.items.find((it) => it.id === id);
    if (!item) {
      return sendJson(res, 404, { error: 'NOT_FOUND' });
    }
    const body = await readJson(req);
    const text = cleanText(body.text, 300);
    if (!text) {
      return sendJson(res, 400, { error: 'TEXT_REQUIRED' });
    }
    if (!Array.isArray(item.comments)) item.comments = [];
    const comment = {
      id: newId('c'),
      author: cleanText(body.author, 24) || '匿名同学',
      authorId: cleanText(body.authorId, 64),
      text,
      createdAt: now()
    };
    item.comments.push(comment);
    item.updatedAt = now();
    save();
    return sendJson(res, 200, { item: publicItem(item, comment.authorId) });
  }

  // POST /api/upload?ext=jpg
  if (parts.length === 2 && parts[1] === 'upload' && method === 'POST') {
    const buf = await readBody(req);
    if (buf.length === 0) {
      return sendJson(res, 400, { error: 'EMPTY' });
    }
    const rawExt = (query.get('ext') || 'jpg').toLowerCase().replace(/[^a-z0-9]/g, '');
    const ext = ['jpg', 'jpeg', 'png', 'gif', 'webp'].includes(rawExt) ? rawExt : 'jpg';
    fs.mkdirSync(UPLOAD_DIR, { recursive: true });
    const name = newId('img') + '.' + ext;
    fs.writeFileSync(path.join(UPLOAD_DIR, name), buf);
    return sendJson(res, 200, { url: '/uploads/' + name });
  }

  return sendJson(res, 404, { error: 'NOT_FOUND' });
}

function serveFile(res, file, type) {
  try {
    const stat = fs.statSync(file);
    if (!stat.isFile()) {
      res.writeHead(404);
      res.end('Not found');
      return;
    }
    res.writeHead(200, { 'Content-Type': type, 'Content-Length': stat.size, 'Cache-Control': 'public, max-age=3600' });
    fs.createReadStream(file).pipe(res);
  } catch (e) {
    res.writeHead(404);
    res.end('Not found');
  }
}

const server = http.createServer(async (req, res) => {
  const url = new URL(req.url || '/', 'http://' + (req.headers.host || 'localhost'));
  try {
    if (req.method === 'OPTIONS') {
      cors(res);
      res.writeHead(204);
      res.end();
      return;
    }

    if (url.pathname.startsWith('/api/')) {
      await handleApi(req, res, url);
      return;
    }

    if (url.pathname.startsWith('/uploads/')) {
      const name = path.basename(decodeURIComponent(url.pathname.slice('/uploads/'.length)));
      const file = path.join(UPLOAD_DIR, name);
      if (!file.startsWith(UPLOAD_DIR)) {
        res.writeHead(403);
        res.end('Forbidden');
        return;
      }
      serveFile(res, file, mimeOf(name));
      return;
    }

    if (url.pathname === '/' || url.pathname === '/index.html') {
      serveFile(res, path.join(PUBLIC_DIR, 'index.html'), 'text/html; charset=utf-8');
      return;
    }

    res.writeHead(404, { 'Content-Type': 'text/plain; charset=utf-8' });
    res.end('校园集市服务运行中，请访问 / 或调用 /api/*');
  } catch (err) {
    if (err && err.message === 'BODY_TOO_LARGE') {
      sendJson(res, 413, { error: 'BODY_TOO_LARGE' });
      return;
    }
    console.error('[market] 请求失败：', err);
    if (!res.headersSent) {
      sendJson(res, 500, { error: 'INTERNAL_ERROR' });
    } else {
      res.end();
    }
  }
});

load();
server.listen(PORT, HOST, () => {
  const nets = [];
  try {
    const ifaces = os.networkInterfaces();
    for (const name of Object.keys(ifaces)) {
      for (const info of ifaces[name] || []) {
        if (info.family === 'IPv4' && !info.internal) {
          nets.push(info.address);
        }
      }
    }
  } catch (e) {
    // ignore
  }
  console.log('');
  console.log('  校园通 · 校园集市实时服务已启动');
  console.log('  ------------------------------------------');
  console.log('  本机访问      http://localhost:' + PORT + '/');
  console.log('  模拟器访问    http://10.0.2.2:' + PORT + '/');
  for (const ip of nets) {
    console.log('  局域网访问    http://' + ip + ':' + PORT + '/');
  }
  console.log('  已有内容      ' + store.items.length + ' 条（数据文件 data.json）');
  console.log('  按 Ctrl+C 停止');
  console.log('');
});