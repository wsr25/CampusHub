# 校园集市实时服务

零依赖 Node.js 服务（Node 18+），只用内置模块 `node:http / fs / path / crypto / os / url`，不需要 `npm install`。

## 启动

```powershell
cd D:\hongmeng\server
node server.mjs              # 默认端口 8787，监听 0.0.0.0
node server.mjs              # 或用 DevEco 自带的 node：
# & "D:\software\devecostudio-windows-6.1.1.460\DevEco Studio\tools\node\node.exe" server.mjs
$env:PORT=9000; node server.mjs   # 换端口
```

启动后终端会打印本机局域网地址（形如 `http://192.168.x.x:8787`），并提示网页版地址。

- 网页版（模拟「别的同学」发布内容）：浏览器打开 `http://localhost:8787/`
- 模拟器里的 App：服务器地址填 `http://10.0.2.2:8787`
- 真机 App：手机与电脑连同一个 Wi-Fi，服务器地址填终端打印的 `http://<电脑局域网IP>:8787`

## 数据存储

- `data.json`：全部集市内容（首次启动自动写入 14 条示例内容）
- `uploads/`：App / 网页上传的图片
- 删除这两个即可恢复初始状态

## 接口一览

| 方法 | 路径 | 说明 |
| --- | --- | --- |
| GET | `/api/health` | 健康检查：`{ ok, name, online, total, serverTime }` |
| GET | `/api/items?deviceId=xxx` | 全部内容（按发布时间倒序），`liked` 字段按 deviceId 计算 |
| GET | `/api/items/:id?deviceId=xxx` | 单条详情（含评论） |
| POST | `/api/items` | 发布内容 `{ kind, title, desc, price, contact, category, image, status, author, authorId }` |
| PUT | `/api/items/:id` | 修改内容（校验 `authorId` 归属，非本人返回 403） |
| DELETE | `/api/items/:id?deviceId=xxx` | 删除内容（校验归属） |
| POST | `/api/items/:id/like` | 点赞/取消 `{ deviceId }` → `{ likes, liked }` |
| POST | `/api/items/:id/comments` | 留言 `{ author, authorId, text }` → `{ item }` |
| POST | `/api/upload?ext=jpg` | 上传图片（请求体为原始二进制），返回 `{ url: "/uploads/xxx.jpg" }` |
| GET | `/uploads/*` | 访问已上传图片 |
| GET | `/` | 网页版集市 |

「在线人数」= 最近 15 秒内访问过接口的不同 `deviceId` 数量。

## 自己验证接口

```powershell
Invoke-RestMethod http://localhost:8787/api/health
(Invoke-RestMethod 'http://localhost:8787/api/items?deviceId=test').items | Select-Object -First 3 title, author, likes, comments
```