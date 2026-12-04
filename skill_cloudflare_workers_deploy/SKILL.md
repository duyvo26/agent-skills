---
name: cloudflare-workers-deploy
description: "Hướng dẫn deploy website tĩnh/SPA (React, Vite, Vue, Astro, HTML thuần) lên Cloudflare Workers Static Assets: wrangler.jsonc, SPA fallback, cache headers, custom domain, free plan limits, kiểm tra trước khi deploy. Actions: setup, deploy, configure, verify, fix. Keywords: cloudflare, workers, static assets, wrangler, deploy web, hosting miễn phí, SPA fallback, not_found_handling, _headers, custom domain, cloudflare pages, CDN"
argument-hint: "[setup|deploy|domain|verify|fix] [project-name]"
metadata:
  author: duyvo26
  version: "1.0.0"
---

# Skill: Deploy Web lên Cloudflare Workers (Static Assets)

## Mục tiêu

Đưa một website tĩnh hoặc SPA (React/Vite, Vue, Astro, HTML thuần) lên CDN Cloudflare, không cần VPS: build ra `dist/`, upload bằng Wrangler, gắn domain thật, cấu hình cache đúng, và kiểm tra được trước khi deploy thật.

Áp dụng khi người dùng nói: "deploy web lên Cloudflare", "host miễn phí", "bỏ VPS", "web chạy cloudflare", "Cloudflare Pages/Workers".

## 1. Chọn đúng sản phẩm (2026)

| Tình huống | Dùng |
|---|---|
| Site tĩnh / SPA mới | **Workers Static Assets** (Cloudflare khuyến nghị cho project mới) |
| Project Pages đang chạy | Giữ Pages, hoặc migrate theo `workers/static-assets/migration-guides/migrate-from-pages` |
| Có VPS, chỉ cần CDN + SSL + WAF | Không deploy: trỏ DNS về Cloudflare, bật proxy cam, SSL Full (strict) |
| Cần SSR, API, cron, queue | Workers (có script) — request động tính theo Workers pricing |

Quy tắc: **không tạo project Pages mới** nếu không có lý do; Workers Static Assets có cùng CDN nhưng không bị giới hạn 500 build/tháng.

## 2. Kiến trúc luồng deploy

```
source code → npm run build → dist/ (HTML, CSS, JS, ảnh)
            → wrangler deploy → upload asset manifest lên Cloudflare
            → CDN phục vụ file tĩnh (miễn phí, không giới hạn request)
```

- Request khớp file trong `dist/` → trả file, **không chạy code**, không tính phí request.
- Request không khớp + không có Worker script → 404, trừ khi bật SPA fallback.
- Mỗi lần deploy tạo một **version**; rollback = chọn version cũ trong dashboard.

## 3. Setup chuẩn (3 file)

### 3.1. `wrangler.jsonc`

```jsonc
{
  "$schema": "./node_modules/wrangler/config-schema.json",
  "name": "ten-worker",                 // trùng tên Worker trên dashboard
  "compatibility_date": "YYYY-MM-DD",   // ngày hiện tại
  "assets": {
    "directory": "./dist",
    "not_found_handling": "single-page-application",  // SPA: mọi URL lạ -> index.html
    "html_handling": "none"              // giữ nguyên .html (cần cho file xác minh Google)
  },
  "workers_dev": true                   // có URL tam *.workers.dev để test
}
```

Chọn `not_found_handling`:
- `"single-page-application"` — React Router, Vue Router: deep link không 404.
- `"404-page"` — site nhiều trang tĩnh, trả `404.html` gần nhất.
- Bỏ trống — trả 404 mặc định.

### 3.2. `package.json`

```json
"scripts": {
  "deploy": "npm run build && wrangler deploy",
  "deploy:dry": "npm run build && wrangler deploy --dry-run"
},
"devDependencies": { "wrangler": "^4" }
```

### 3.3. `public/_headers` (cache, tuỳ chọn nhưng nên có)

```
/assets/*
  Cache-Control: public, max-age=2592000, immutable

/images/*
  Cache-Control: public, max-age=604800

/data/*
  Cache-Control: no-cache, must-revalidate
```

- File phải nằm trong thư mục assets sau build (`public/` của Vite → `dist/_headers`).
- HTML mặc định đã là `public, max-age=0, must-revalidate` — không cần khai báo.
- Asset có hash trong tên (Vite) mới được `immutable`; file không hash thì để ngắn.

## 4. Quy trình 4 bước

1. **Domain về Cloudflare**: dashboard → Add a site → đổi nameserver tại registrar → chờ Active. (Bỏ qua nếu domain đã ở Cloudflare.)
2. **Login**: `npx wrangler login` → browser → Allow. Lưu ý: Wrangler ghi config vào `~/Library/Preferences/.wrangler` (macOS) — chạy trong shell bình thường, không chạy trong sandbox chặn `$HOME`.
3. **Deploy**: `npm run deploy` → tạo Worker + URL `https://<name>.<account>.workers.dev`.
4. **Gắn domain**: dashboard → Workers & Pages → Worker → Settings → Domains & Routes → Add custom domain (thêm cả `www`). SSL tự cấp, không cần certbot.

## 5. Tương đương nginx → Cloudflare

| nginx | Cloudflare |
|---|---|
| `try_files $uri $uri/ /index.html` | `assets.not_found_handling: "single-page-application"` |
| `location /assets/ { expires 30d; }` | `_headers`: `/assets/*` + `max-age=2592000, immutable` |
| `location /data/ { no-cache }` | `_headers`: `/data/*` + `no-cache, must-revalidate` |
| `gzip on` | Tự động (Brotli) |
| `certbot --nginx` | SSL tự động |
| `server_name` | Custom domain trong dashboard |

## 6. Giới hạn & chi phí (đã kiểm chứng 12/2026)

| Hạng mục | Free |
|---|---|
| Request tới file tĩnh | Miễn phí, không giới hạn |
| Request chạy Worker code | 100.000/ngày, CPU 10 ms/lần |
| Số Worker | 100 (paid: 500) |
| File mỗi version | 20.000 (paid: 100.000) |
| Kích thước 1 file | 25 MiB |
| Băng thông / egress | Không tính tiền |

Paid: 5 USD/tháng, gồm 10 triệu request + 30 triệu CPU-ms.

## 7. Kiểm tra trước khi deploy (bắt buộc)

```bash
npm run build                                   # typecheck + build
npx wrangler deploy --dry-run                   # đọc đúng số file trong dist/
npx wrangler dev --port 8788                    # chạy local bằng workerd
curl -sI http://127.0.0.1:8788/ | grep -i cache-control        # HTML: must-revalidate
curl -sI http://127.0.0.1:8788/assets/<file>.js | grep -i cache-control  # 30 ngày immutable
curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:8788/duong-dan-sau   # 200, không 404
```

`--dry-run` không cần tài khoản → dùng được trong CI. Kết quả đúng phải là `Read N files from the assets directory`.

## 8. Lỗi thường gặp

| Triệu chứng | Nguyên nhân | Cách sửa |
|---|---|---|
| Deep link 404 | Thiếu SPA fallback | Thêm `not_found_handling` |
| Deploy báo 0 file | Sai `assets.directory` | Trỏ đúng `./dist` (hoặc `./build`, `./out`) |
| File xác minh Google (`googleXXXX.html`) trả 307, mất đuôi `.html` | Mặc định `html_handling: "auto-trailing-slash"` bỏ `.html` | Thêm `assets.html_handling: "none"`; file phải nằm trong `public/` để vào `dist/` |
| File >25 MiB bị từ chối | Giới hạn 25 MiB/file | Chia thành phần <20 MiB trong `parts/<sha256-12>/` rồi build chèn danh sách phần (xem §10.1); hoặc đưa lên R2 trỏ subdomain |
| Video Safari không seek | Static assets không trả `Range`/206 | Route path qua Worker, tự trả 206 hoặc dùng R2/Stream |
| 429 khi tải cao | `run_worker_first` vượt quota free | Bỏ `run_worker_first` cho path tĩnh |
| Custom domain lỗi | Domain chưa dùng nameserver Cloudflare | Add site + đổi NS trước |
| Build Git fail | Tên Worker dashboard ≠ `name` trong wrangler | Đổi cho khớp |
| `EPERM ... .wrangler` | Sandbox/CI chặn `$HOME` | `HOME` + `XDG_CONFIG_HOME` trỏ thư mục tạm |

## 9. Checklist

- [ ] `wrangler.jsonc` có `assets.directory` đúng thư mục build
- [ ] SPA: đã bật `not_found_handling: "single-page-application"`
- [ ] `_headers` có trong `dist/` sau build
- [ ] `npm run deploy:dry` đọc đúng số file
- [ ] `wrangler dev` + curl: HTML revalidate, asset immutable, deep link 200
- [ ] Domain đã Active trên Cloudflare trước khi Add custom domain
- [ ] `VITE_SITE_URL` / biến domain đã set trước khi build (SEO/canonical)
- [ ] File lớn (>25 MiB) đã chia phần content-addressed hoặc chuyển sang R2
- [ ] `_headers` không có hai quy tắc cùng khớp một path (Cloudflare nối header, không ghi đè)

## 10. Kinh nghiệm thực chiến (đã kiểm chứng 12/2026)

Rút ra khi deploy một site có asset nhị phân 53 MiB (Gaussian Splatting PLY) lên
Workers Static Assets.

### 10.1 File > 25 MiB: chia phần content-addressed, đừng chỉ nén

Nén gzip/brotli gần như vô ích với dữ liệu đã nén (PLY/LAS/GLB/ảnh). Cách đã chạy:

1. Build chia file thành các phần < 20 MiB, đặt trong thư mục **content-addressed**:

```
point_cloud.parts/0f05c2fc00a4/part-000.ply   (20 MiB)
point_cloud.parts/0f05c2fc00a4/part-001.ply   (20 MiB)
point_cloud.parts/0f05c2fc00a4/part-002.ply   (12.6 MiB)
point_cloud.ply.manifest.json
```

```json
{ "file": "point_cloud.ply", "version": "0f05c2fc00a4", "size": 55187481,
  "parts": [{ "path": "point_cloud.parts/0f05c2fc00a4/part-000.ply", "size": 20971520 }] }
```

2. Build **nhúng** danh sách phần vào `index.html` (không dò manifest lúc chạy —
   tránh 404 đỏ trong console và 1 RTT):

```html
<script>window.__SCENE_PARTS__ = { "file": "point_cloud.ply", "parts": [ ... ] };</script>
```

3. Loader nối `ArrayBuffer` của các phần → `Blob` → `URL.createObjectURL`, rồi
   **truyền format tường minh** cho thư viện: blob URL không có đuôi file nên lib
   báo `File format not supported` (gặp thật với `@mkkellogg/gaussian-splats-3d`,
   phải dùng `SceneFormat.Ply`).

4. `_headers` cho phần: `/point_cloud.parts/*` → `max-age=31536000, immutable`
   (an toàn vì đường dẫn đổi theo hash mỗi lần build).

Lưu ý: cách này tải cả file vào RAM (53 MB → Blob thêm 53 MB). File rất lớn, cần
`Range`/seek (video) thì dùng R2 (R2 trả 206) hoặc route qua Worker.

### 10.2 `_headers`: quy tắc chồng nhau bị NỐI, không ghi đè

Thực tế gặp: `/*.js` (600s) + `/libs/*` (30 ngày) cho ra
`Cache-Control: public, max-age=600, must-revalidate, public, max-age=2592000` — sai
ý định. Giữ các quy tắc **rời nhau**: chỉ khai báo cho asset bất biến
(`/libs/*`, `/parts/*`, ảnh/audio cố định), còn HTML/JS/CSS để mặc định
`public, max-age=0, must-revalidate`.

Kiểm bằng `curl -sI http://127.0.0.1:8788/<path> | grep -i cache-control`;
trên macOS dùng `grep -i` chứ **không** dùng `awk 'BEGIN{IGNORECASE=1}'` (BSD awk
không hỗ trợ, sẽ tưởng header biến mất). `wrangler dev` chỉ nạp lại `_headers`
sau khi restart.

### 10.3 Kiểm thử 4 tầng, không cần tài khoản

1. `npm run build` — build fail nếu có file > 25 MiB hoặc > 20.000 file.
2. `npm run verify` — kiểm lại kích thước/số file + hash nối các phần khớp file gốc.
3. `npx wrangler@4 deploy --dry-run` — "Read N files from the assets directory".
4. `npx wrangler@4 dev --port 8788` + `curl -I` cho status/header/redirect.
5. Headless Chrome đọc DOM/console (`window.__viewer...`, network 200) để chắc asset
   nặng nạp đủ — **không cần chụp ảnh màn hình**.

Ghi chú: dry-run báo `Read N files` **gồm cả thư mục** (15 file + 3 thư mục → 18).
`/index.html` trả 307 về `/` là bình thường với `html_handling` mặc định; deep link
vẫn 200 nhờ `not_found_handling: "single-page-application"`.
