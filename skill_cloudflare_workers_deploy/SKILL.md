---
name: cloudflare-workers-deploy
description: "Deploy FULL-STACK lên Cloudflare bằng Workers: static assets (React/Vite/Vue/Astro) + API TypeScript (Hono) + D1 (SQLite) + R2 (file upload) + JWT cookie auth, trên free tier. Gồm: wrangler.jsonc đầy đủ binding, tạo D1/R2/secret, migration schema + migration DỮ LIỆU từ server cũ, SPA fallback, _headers cache, custom domain, và bẫy đã gặp thật (D1 không cho BEGIN/COMMIT, 50 query/invocation, PBKDF2 100k vượt 10ms CPU, Tailwind v4 ghi đè bởi CSS không layer). Actions: setup, deploy, migrate, configure, verify, fix, rollback. Keywords: cloudflare, workers, d1, r2, hono, wrangler, static assets, spa fallback, not_found_handling, custom domain, migration sqlite sang d1, free tier limits, cascade layers, tailwind v4, pbkdf2 workers, jwt cookie, 10042 10085 1102, deploy web mien phi, bo vps"
argument-hint: "[setup|deploy|migrate|d1|r2|domain|verify|fix|rollback] [project-name]"
metadata:
  author: duyvo26
  version: "2.0.0"
---

# Skill: Cloudflare Workers — Deploy Full-Stack (Static + API + D1 + R2)

## Mục tiêu

Đưa **toàn bộ hạ tầng** một web app (frontend SPA + backend API + database + file upload)
lên Cloudflare, không cần VPS: một Worker duy nhất phục vụ cả file tĩnh và `/api/*`,
D1 thay SQLite, R2 thay thư mục upload, chạy được trên free tier.

Áp dụng khi người dùng nói: "đưa hạ tầng lên Cloudflare", "bỏ VPS", "dùng D1",
"host miễn phí full-stack", "migrate FastAPI/Node backend sang Workers".

## 0. Chọn đúng sản phẩm trước khi làm

| Tình huống | Dùng | Free? |
|---|---|---|
| Chỉ site tĩnh / SPA | **Workers Static Assets** | ✅ |
| SPA + API nhỏ (CRUD, auth) | **Workers** (TypeScript/Hono) + Static Assets chung 1 Worker | ✅ |
| Cần DB quan hệ | **D1** (SQLite) | ✅ |
| Cần lưu file/ảnh/video | **R2** | ✅ |
| Backend Python/FastAPI | **Python Workers** (GA 21/09/2026, chạy FastAPI được) | ⚠️ rủi ro CPU 10ms |
| Cần binary native, Docker, pandas, ffmpeg | **Containers** | ❌ chỉ Paid ($5/tháng min) |
| Cần WebSocket/state realtime | **Durable Objects** | ✅ (SQLite-backed) |

**Quy tắc chọn backend:** ưu tiên **TypeScript + Hono**. Python Workers chạy được
FastAPI nhưng CPU free chỉ 10 ms/request; Pyodide + FastAPI + Pydantic vượt xa mức đó
(đã có báo cáo worker Python tối giản vượt 10 ms). Nếu bắt buộc giữ Python → phải
lên Paid hoặc chấp nhận lỗi 1102 lẻ tẻ.

## 1. Giới hạn free tier (kiểm chứng 12/2026)

| Hạng mục | Free |
|---|---|
| Request tới **file tĩnh** | Không giới hạn, không tính phí |
| Request chạy **Worker code** | 100.000/ngày (reset 00:00 UTC) |
| **CPU** mỗi request | **10 ms** ← ràng buộc khó nhất |
| Memory / isolate | 128 MB |
| Subrequest / request | 50 (nội bộ D1/R2/KV: 1000) |
| Số Worker | 100 |
| Static asset | 20.000 file / version, 25 MiB / file |
| **D1** | 5 GB/tài khoản, **500 MB/database**, 10 database, **5M rows read + 100k rows written/ngày**, 50 query/invocation, Time Travel 7 ngày |
| **R2** | 10 GB-month, 1M Class A + 10M Class B op/tháng, **egress miễn phí** |
| **KV** | 100k read/ngày, 1k write/ngày, 1 GB |
| **Durable Objects** | Có trên Free (SQLite backend), 5 GB/tài khoản |
| **Queues** | 10k op/ngày, message 128 KB, giữ 24 h |
| **Cron Triggers** | 5 / tài khoản |

Paid: $5/tháng (10M request + 30M CPU-ms + CPU limit 30 s/request).

## 2. Kiến trúc chuẩn: MỘT Worker làm tất cả

```
Browser ─┬─ GET /            → Static Assets (miễn phí) → SPA fallback index.html
         └─ /api/*           → Worker script (Hono) → D1 / R2
```

```jsonc
// wrangler.jsonc
{
  "$schema": "node_modules/wrangler/config-schema.json",
  "name": "myapp",
  "main": "src/index.ts",
  "compatibility_date": "YYYY-MM-DD",        // ngày hiện tại
  "compatibility_flags": ["nodejs_compat"],
  "assets": {
    "directory": "frontend/dist",
    "binding": "ASSETS",
    "run_worker_first": ["/api/*"],          // CHỈ /api vào Worker -> tiết kiệm quota
    "not_found_handling": "single-page-application"
  },
  "d1_databases": [{
    "binding": "DB", "database_name": "myapp",
    "database_id": "REPLACE_WITH_D1_ID",     // lấy từ wrangler d1 create
    "migrations_dir": "migrations"
  }],
  "r2_buckets": [{ "binding": "BUCKET", "bucket_name": "myapp-uploads" }],
  "vars": {
    "TITLE_APP": "My App",
    "ALLOW_ORIGINS": "http://localhost:3004,https://myapp.com"
  },
  "observability": { "enabled": true }
}
```

Điểm quan trọng:
- `run_worker_first: ["/api/*"]`: file tĩnh **không** đi qua Worker → không tốn 100k request/ngày.
- `not_found_handling: "single-page-application"`: deep link (`/history`, `/admin`) trả 200.
- Secret (`SECRET_KEY`…) **không** để trong `vars` — dùng `wrangler secret put`.

## 3. Quy trình 8 bước từ 0 → live

```bash
# 1. dependency
npm install                     # root: hono, jose, bcryptjs, wrangler
cd frontend && npm install && cd ..

# 2. đăng nhập (mở browser, bấm Allow)
npx wrangler login

# 3. D1
npx wrangler d1 create myapp    # → copy database_id vào wrangler.jsonc
# 4. R2  (PHẢI bật R2 trong Dashboard trước, xem §11 mã 10042)
npx wrangler r2 bucket create myapp-uploads

# 5. schema + data
npx wrangler d1 migrations apply myapp --remote

# 6. secret
openssl rand -base64 32 | npx wrangler secret put SECRET_KEY

# 7. build
cd frontend && npm run build && cd ..

# 8. deploy
npx wrangler deploy
```

Scripts nên có trong `package.json`:

```json
"scripts": {
  "dev": "wrangler dev",
  "deploy": "wrangler deploy",
  "db:migrate": "wrangler d1 migrations apply myapp --remote",
  "db:migrate:local": "wrangler d1 migrations apply myapp --local",
  "typecheck": "tsc --noEmit"
}
```

Dev local: `wrangler dev` (port 8787) + Vite (`server.proxy['/api'] → http://127.0.0.1:8787`).
Nhớ tạo `.dev.vars` (gitignore) cho secret khi dev.

## 4. Static assets: SPA, cache, nginx → Cloudflare

| nginx | Cloudflare |
|---|---|
| `try_files $uri $uri/ /index.html` | `assets.not_found_handling: "single-page-application"` |
| `expires 30d` cho `/assets/` | `_headers`: `/assets/*` → `max-age=2592000, immutable` |
| `gzip on` | Tự động Brotli |
| `certbot --nginx` | SSL tự động |
| `server_name` | Custom domain trong Dashboard |

`public/_headers` (Vite copy vào `dist/`):

```
/assets/*
  Cache-Control: public, max-age=2592000, immutable
```

- HTML mặc định `max-age=0, must-revalidate` — không cần khai báo.
- **`_headers` chồng nhau thì Cloudflare NỐI giá trị, không ghi đè** → giữ quy tắc rời nhau.
- `wrangler dev` chỉ nạp lại `_headers` sau khi restart.

## 5. D1 (SQLite trên Cloudflare) — khác biệt phải biết

### 5.1 API truy vấn

```ts
const row  = await c.env.DB.prepare('SELECT * FROM users WHERE id = ?').bind(id).first<User>();
const rows = await c.env.DB.prepare('SELECT * FROM users WHERE is_deleted = ?').bind(0).all<User>();
await c.env.DB.prepare('UPDATE users SET role = ? WHERE id = ?').bind(role, id).run();
```

Placeholder là `?` — **không** `%s`/`:name`. Không cần ORM; Drizzle là tuỳ chọn.

### 5.2 Bảng giới hạn cứng

| Mục | Giới hạn |
|---|---|
| Transaction | **KHÔNG** `BEGIN` / `COMMIT` / `SAVEPOINT` → dùng `DB.batch([...])` hoặc `UPDATE … RETURNING` |
| Query / 1 invocation | **50** (Free) — 1 `batch()` tính 1 |
| Độ dài câu SQL | 100 KB |
| Số tham số bind | 100 |
| Kích thước 1 row / BLOB | 2 MB |
| Cột / bảng, cột / kết quả | 100 |
| Migration | `wrangler d1 migrations apply` (bảng `d1_migrations`), **không** tự ALTER như code cũ |

### 5.3 Viết migration

`migrations/0001_init.sql` — schema; `migrations/0002_seed.sql` — data.
D1 **không có** `PRAGMA legacy_alter_table`; muốn thêm cột thì viết `ALTER TABLE ADD COLUMN` trong file migration mới.

Bẫy: `AUTOINCREMENT` cần `sqlite_sequence` đúng, nếu không id bị cấp lại sau khi import.

## 6. R2 (file upload)

### 6.1 Layout key (thay thư mục local)

```
uploads/<uuid>.<ext>     file đang sống
trash/<uuid>.<ext>       file đã xoá mềm
```

Mapping từ code cũ: `DOWNLOAD_DIR` → `uploads/`, `TRASH_DIR` → `trash/`.

### 6.2 Endpoint mẫu

```ts
// upload (admin)
const form = await c.req.formData();
const file = form.get('file') as File;
if (file.size > 25 * 1024 * 1024) return c.json({ detail: 'File quá lớn' }, 400);
const ext = name.slice(name.lastIndexOf('.')).toLowerCase();
if (!ALLOW.includes(ext)) return c.json({ detail: 'Định dạng không cho phép' }, 400);
const key = `uploads/${crypto.randomUUID()}${ext}`;
await c.env.BUCKET.put(key, await file.arrayBuffer(), { httpMetadata: { contentType: mime } });

// serve inline (ảnh công khai)
const obj = await c.env.BUCKET.get(`uploads/${name}`) ?? await c.env.BUCKET.get(`trash/${name}`);
if (!obj) return c.json({ detail: 'File not found' }, 404);
return new Response(obj.body, { headers: {
  'Content-Type': obj.httpMetadata?.contentType ?? 'application/octet-stream',
  'Cache-Control': 'public, max-age=31536000, immutable',
}});

// list (admin) — dùng prefix, KHÔNG liệt kê cả bucket
const list = await c.env.BUCKET.list({ prefix: 'uploads/' });
```

Quy ước: `include_deleted=true` → liệt kê **chỉ** `trash/`, ngược lại **chỉ** `uploads/`
(đừng trộn 2 prefix làm 1 danh sách — UI sẽ sai).

### 6.3 An toàn

- Chặn path traversal: `filename` phải khớp `/^[A-Za-z0-9._-]+$/`.
- Validate size + extension allowlist ngay tại Worker (code tự host thường không có).
- Bulk: tuần tự hoặc chia lô ≤ 40 — subrequest free chỉ 50.

## 7. Auth trên Workers

### 7.1 Băm mật khẩu: chi phí CPU là ràng buộc thật

Đo thực tế PBKDF2-SHA256 (native, 32-byte output):

| Vòng | Thời gian |
|---|---|
| 10.000 | ~5,5 ms |
| 50.000 | ~12 ms |
| **100.000** | **~345 ms** |
| 600.000 | ~2.300 ms |

→ **Không có cấu hình nào lọt 10 ms CPU của Free.** Chọn:

| Bối cảnh | Cách làm |
|---|---|
| Có thể lên Paid ($5) | Giữ 100k+ vòng, CPU 30 s thoải mái |
| Bắt buộc Free | 100k vòng + chấp nhận login/register có thể trả 1102; hoặc hạ 10k + bật Turnstile + rate limit |
| Legacy bcrypt | `bcryptjs.compare` (pure JS) rồi **rehash sang PBKDF2** ngay trong request đó |

```ts
// Workers không có bcrypt native -> WebCrypto PBKDF2
const salt = crypto.getRandomValues(new Uint8Array(16));
const bits = await crypto.subtle.deriveBits(
  { name: 'PBKDF2', hash: 'SHA-256', salt, iterations: 100_000 }, key, 256);
```

So sánh hash phải **constant-time** (XOR tích luỹ, không return sớm).

### 7.2 Session: cookie HttpOnly thay localStorage

```
Set-Cookie: app_token=<jwt>; HttpOnly; Secure; SameSite=Lax; Path=/; Max-Age=604800
```

- JWT HS256 (dùng `jose`), payload giữ nguyên như bản cũ để không phải sửa frontend.
- `Max-Age` của cookie và `exp` của token phải **bằng nhau** — lệch nhau sinh bug khó hiểu.
- `fetch` cần `credentials: 'include'`; frontend bỏ hẳn `localStorage` (XSS đọc được token sống 1 năm).
- `Secure` khiến cookie bị bỏ qua trên `http://localhost` → dev vẫn phải gửi `Authorization: Bearer`.

### 7.3 Middleware: `requireAdmin` PHẢI tự xác thực

Bug đã gặp: `requireAdmin` chỉ đọc `c.get('user')` → route nào dùng nó một mình
(`app.get('/x', requireAdmin, h)`) **luôn 401**, vì `requireAuth` chưa chạy.

```ts
export const requireAdmin: MiddlewareHandler<AppEnv> = async (c, next) => {
  let user = c.get('user');
  if (!user) {                                   // tự xác thực nếu chưa có middleware trước
    const token = extractToken(c);
    if (!token) return c.json({ detail: 'Token không hợp lệ hoặc hết hạn' }, 401);
    const payload = await verifyToken(token, c.env.SECRET_KEY);
    if (!payload) return c.json({ detail: 'Token không hợp lệ hoặc hết hạn' }, 401);
    user = payload; c.set('user', user);
  }
  if (user.role !== 'admin') return c.json({ detail: 'Chỉ Admin mới có quyền' }, 403);
  await next();
};
```

Thêm: `SECRET_KEY` rỗng/ngắn < 16 ký tự → trả 500 rõ ràng, **không** ký bằng chuỗi rỗng.
Và không bao giờ trả cột `password` ra response.

## 8. Migration DỮ LIỆU từ server cũ (chỗ dễ mất data nhất)

### 8.1 Nguyên tắc

1. **Không tin DB trong repo.** DB commit sẵn thường là snapshot dev cũ. Luôn lấy bản
   dump mới nhất từ server (`scp` file `.db` + thư mục upload).
2. **Không đếm số dòng để kết luận "đã migrate xong".** Phải so **từng dòng, từng cột**.
3. File upload nằm trên đĩa server, **không** nằm trong git → phải copy riêng.

### 8.2 Sinh migration từ dump

```bash
# export schema + data (giữ ĐÚNG tên cột, không phụ thuộc thứ tự)
node scripts/import-dump.mjs _DATA_SERVER/app.db > migrations/0003_sync_live_data.sql
```

Yêu cầu của generator:
- `DELETE FROM <table>;` trước mỗi `INSERT` → áp được lên DB đã seed bản cũ (idempotent).
- Escape `'` → `''`.
- Rewrite URL tuyệt đối của domain cũ thành **đường dẫn tương đối**:
  `https://oldsite.com/api/v1/upload-file/…` → `/api/v1/upload-file/…`
- Copy `sqlite_sequence` để `AUTOINCREMENT` không cấp lại id đã dùng.
- Nhiều dòng `INSERT ... VALUES (...),(...)` OK; **không** bọc `BEGIN/COMMIT` (D1 từ chối).

### 8.3 Copy file lên R2

```bash
unzip -q -j _DATA_SERVER/download.zip -d _tmp/files
for f in _tmp/files/*; do
  n=$(basename "$f"); case "${n##*.}" in png|PNG) t=image/png;; jpg|JPG) t=image/jpeg;; esac
  npx wrangler r2 object put "myapp-uploads/uploads/$n" --file "$f" --content-type "$t" --remote
done
```

`wrangler r2 object list` trên bản 4.x **không có** lệnh list — kiểm bằng
`wrangler r2 object get` hoặc đọc qua Worker `/list`.

### 8.4 Verify row-level (bắt buộc)

Đọc cả 2 nguồn bằng `node:sqlite` (Node 22+), canonical hoá key rồi so từng dòng:

```js
const norm = (rows) => rows.map(r => JSON.stringify(Object.fromEntries(
  Object.keys(r).sort().map(k => [k, r[k] === null ? '<null>' : String(r[k])])
))).sort();
console.log(norm(src).join() === norm(d1).join());   // phải true cho MỌI bảng
```

So cả API công khai giữa site cũ và site mới — bỏ khác biệt domain và thứ tự key:

```js
canon(strip(live.partners)) === canon(strip(worker.partners))
```

### 8.5 Data chỉ admin mới đọc được (users, submissions)

Nếu không có quyền DB server thì **không lấy được** qua API public.
Đừng "quên" phần này — thiếu users = mất toàn bộ tài khoản khách.
Cách đúng: `scp` file `.db` từ server, hoặc export qua endpoint admin có token.

## 9. Tailwind v4 + CSS inline: bẫy cascade layers (đã gây vỡ layout thật)

### 9.1 Triệu chứng

- Padding/margin của **mọi** element = 0: chữ dính sát lề trái, `mx-auto` không canh giữa.
- `px-6`, `py-12`, `mx-auto` **có** trong file CSS build nhưng computed = `0px`.
- Đo DOM: `h1.getBoundingClientRect().x === 0` trong khi container đáng lẽ phải có lề.

### 9.2 Nguyên nhân

Tailwind v4 bỏ utilities vào `@layer utilities`. CSS **không nằm trong layer**
(ví dụ khối `<style>` inline trong `index.html`) **luôn thắng CSS có layer**, trước cả
khi xét specificity. Nên một rule reset kiểu:

```css
*, *::before, *::after { box-sizing: border-box; margin: 0; padding: 0; }
```

đè chết `.px-6` và `.mx-auto`.

Với Tailwind CDN (bản cũ) thì mọi thứ đều **không layer** → `.px-6` thắng `*` nhờ
specificity (class > universal) → không lỗi. **Bug chỉ xuất hiện sau khi chuyển sang
Tailwind build-time** → rất dễ bị hiểu nhầm là "design bị đổi".

### 9.3 Cách sửa

Bỏ `margin: 0; padding: 0` khỏi rule reset (Tailwind Preflight đã reset trong base layer):

```css
*, *::before, *::after { box-sizing: border-box; }
```

Nếu buộc phải giữ cả khối CSS inline: khai báo thứ tự layer ở **đầu** khối inline
`@layer legacy, theme, base, components, utilities;` rồi bọc nội dung trong
`@layer legacy { … }` — nhưng cách này làm rule element-selector trong đó yếu đi,
dễ vỡ typography. Ưu tiên cách bỏ reset.

### 9.4 Verify bằng DOM, không cần ảnh chụp

```js
// trước/sau khi sửa: padding phải > 0, x phải bằng lề container
const g = document.querySelector('[class*="max-w-7xl"][class*="grid"]');
const cs = getComputedStyle(g);
({ padL: cs.paddingLeft, cols: cs.gridTemplateColumns });
```

Đối chiếu bản cũ và bản mới bằng **fingerprint** (x, y, width, height, display,
paddingLeft, textAlign, fontSize, color) tại 1280px và mobile; so cả
`document.documentElement.scrollHeight`. Bằng nhau = layout tương đương.

## 10. Kiểm thử 5 tầng (không cần tài khoản cho tầng 1–3)

```bash
# 1. typecheck + build
npm run typecheck
cd frontend && npm run build && cd ..

# 2. cấu hình + bundle
npx wrangler deploy --dry-run        # phải in "Read N files from the assets directory" + đủ binding

# 3. SQL hợp lệ trên engine D1 local
npx wrangler d1 migrations apply myapp --local

# 4. chạy thật + curl
npx wrangler dev --port 8788
curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:8788/
curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:8788/history      # SPA: 200
curl -s http://127.0.0.1:8788/api/v1/partners | head -c 120
curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:8788/api/v1/private  # 401
# 5. R2 vòng đời: upload -> list -> view -> soft delete -> list trash -> restore -> xoá thật
```

Checklist trước khi báo xong:

- [ ] `tsc --noEmit` sạch, `wrangler deploy --dry-run` OK
- [ ] migration chạy được cả `--local` và `--remote`
- [ ] `/` 200, deep link SPA 200, asset CSS/JS 200 đúng content-type
- [ ] API public 200, API admin không token 401, sai password 401, user thường 403
- [ ] D1: đếm **và** so từng dòng với nguồn
- [ ] R2: upload → view (đúng bytes) → trash → restore → xoá
- [ ] DOM fingerprint khớp bản cũ ở desktop + mobile (nếu là migrate)
- [ ] `SECRET_KEY` đã `wrangler secret put`, không nằm trong repo
- [ ] `.dev.vars`, `node_modules`, `.wrangler`, `_DATA_SERVER/` đã gitignore

## 11. Lỗi thường gặp (mã lỗi thật)

| Triệu chứng | Nguyên nhân | Cách sửa |
|---|---|---|
| `10042 Please enable R2` | R2 chưa bật cho tài khoản | Dashboard → R2 → Enable (Free vẫn cần thao tác này) |
| `10085 R2 bucket not found` khi deploy | Bucket chưa tạo nhưng `wrangler.jsonc` đã khai | Tạo bucket trước, hoặc tạm deploy bằng config không có `r2_buckets` |
| `1102 Worker exceeded resource limits` | Vượt 10 ms CPU (thường do hash mật khẩu) | Giảm vòng PBKDF2, hoặc lên Paid |
| `EPERM .../Library/Preferences/.wrangler` | Sandbox/CI chặn `$HOME` | `HOME` + `WRANGLER_HOME` trỏ thư mục trong workspace |
| `wrangler dev` báo EPERM registry | Cùng lý do trên | Như trên; `wrangler` 4 dùng `$HOME` cho registry |
| `Too many redirects`/deep link 404 | Thiếu `not_found_handling` | Bật `single-page-application` |
| Deploy báo 0 file | `assets.directory` sai | Trỏ đúng thư mục build |
| `wrangler r2 object list` không tồn tại | CLI 4.x không có lệnh list | Dùng `wrangler r2 object get` hoặc API `/list` |
| Mọi padding/margin = 0, layout dính lề | CSS không layer đè `@layer utilities` | §9 |
| Login 500 "Server chưa cấu hình SECRET_KEY" | Thiếu secret | `wrangler secret put SECRET_KEY` |
| Cookie không gửi khi dev localhost | `Secure` bị bỏ trên HTTP | Dev dùng `Authorization: Bearer` |
| File `.html` xác minh Google bị 307 | `html_handling` mặc định bỏ `.html` | `assets.html_handling: "none"` |
| Custom domain lỗi | Domain chưa dùng nameserver Cloudflare | Add site + đổi NS trước |
| `_headers` ra 2 giá trị cache | Nhiều quy tắc cùng khớp, Cloudflare nối | Giữ quy tắc rời nhau |
| File > 25 MiB bị từ chối | Giới hạn static asset | Chia phần content-addressed, hoặc đưa lên R2 |
| Video Safari không seek | Static assets không trả `Range`/206 | Route qua Worker hoặc dùng R2/Stream |

## 12. Vận hành & rollback

```bash
npx wrangler deployments list            # các version
npx wrangler rollback [version-id]       # về bản trước
npx wrangler tail                        # log realtime
npx wrangler secret put SECRET_KEY       # xoay secret (mọi session cũ mất hiệu lực)
npx wrangler d1 time-travel restore myapp --timestamp=...   # D1 PITR (7 ngày free)
```

- Mỗi `deploy` = 1 version; rollback không cần build lại.
- Sửa data sai: ưu tiên `time-travel` / migration bù, đừng `DELETE` tay trên production.

## 13. Anti-pattern

- ❌ Deploy Worker "làm tất cả" mà không có `run_worker_first` → mọi request ảnh tính vào 100k/ngày.
- ❌ Nhét `SECRET_KEY` vào `vars` (vars là plaintext, hiện trong dashboard).
- ❌ Tin DB commit trong repo là production.
- ❌ Kết luận migrate xong vì `SELECT COUNT(*)` khớp.
- ❌ Dùng `BEGIN/COMMIT` trong file migration D1.
- ❌ Vòng `for` gọi `await` 100 lần trên D1/R2 (vượt 50 subrequest + 50 query).
- ❌ Giữ khối `<style>` reset toàn cục khi đã chuyển Tailwind sang build-time.
- ❌ So sánh layout bằng cảm nhận — phải đo DOM rect/computed style.
