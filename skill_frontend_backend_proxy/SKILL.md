---
name: frontend-backend-proxy
description: Hướng dẫn cấu hình frontend React/Vite, Next.js, Vue, Nuxt, Angular, Astro kết nối backend qua proxy (dev server proxy, preview proxy, nginx/Cloudflare). Dùng khi bắt đầu dự án mới có frontend + backend, khi gặp lỗi CORS/mixed content/API base URL, hoặc khi cần chuyển frontend gọi /api same-origin vào local backend thay vì proxy ngoài. Với dự án mới BẮT BUỘC hỏi lập trình viên chọn hướng "proxy link ngoài (external proxy URL)" hay "proxy call local (same-origin /api -> local backend)" trước khi code cấu hình API. Keywords: proxy api, VITE_API_BASE_URL, VITE_API_PROXY_TARGET, server.proxy, preview.proxy, next rewrites, vue proxy, nuxt proxy, angular proxy.conf, CORS, mixed content, same-origin, local backend, API gateway.
---

# Frontend ↔ Backend qua Proxy

## Mục tiêu

Giúp agent chọn và cấu hình đúng cách frontend gọi backend theo hai hướng:

1. **Proxy link ngoài (external proxy link)** — frontend gọi một URL backend public qua edge/proxy bên ngoài (Cloudflare, API gateway, nginx edge, domain `api.*`).
2. **Proxy call local (local proxy)** — frontend gọi đường dẫn tương đối `/api` cùng origin; dev server và/hoặc reverse proxy nội bộ chuyển tiếp `/api` vào backend local (`127.0.0.1:<port>`).

Mục tiêu là tránh CORS, mixed content, hardcode `localhost`, lộ backend nội bộ và cấu hình sai giữa dev với production.

## Quy tắc bắt buộc với dự án mới

Khi bắt đầu dự án mới có frontend + backend (hoặc lần đầu nối frontend với API), **trước khi tạo file cấu hình API/proxy**, phải hỏi lập trình viên chọn hướng. Dùng tool `question` nếu có; nếu không có thì hỏi bằng text và dừng chờ trả lời.

Câu hỏi chuẩn:

- Header: `Kiểu kết nối frontend → backend`
- Question: `Bạn muốn frontend gọi backend theo hướng nào?`
- Options:
  1. `Proxy call local (Recommended)` — Frontend gọi `/api` cùng origin; Vite/Next/Vue/Nuxt/Angular proxy (dev/preview) hoặc nginx nội bộ chuyển tiếp vào backend local. Không cần CORS, không lộ port backend, hợp khi frontend và backend cùng server/monorepo.
  2. `Proxy link ngoài` — Frontend gọi URL backend public qua proxy/edge riêng (ví dụ `https://api.domain.com` hoặc `/api` do Cloudflare/API gateway xử lý). Phù hợp static hosting/CDN/serverless hoặc backend tách hạ tầng; cần HTTPS và CORS chính xác.
  3. (Tùy chọn) `Đã có cấu hình — giữ nguyên` — Chỉ dùng khi dự án đã có API URL/proxy rõ ràng; agent phải đọc code/env hiện tại trước và không tự đổi hành vi.

Không tự mặc định chọn thay người dùng. Nếu người dùng đã nói rõ trong yêu cầu (ví dụ "dùng proxy local" / "gọi API external") thì ghi nhận lựa chọn đó và không hỏi lại.

## Khi nào dùng

- Dự án mới có React/Vite, Next.js, Vue, Nuxt, Angular, Astro hoặc frontend tĩnh gọi API.
- Lỗi CORS, preflight, `Mixed Content`, `ERR_CONNECTION_REFUSED`, `localhost` vs `127.0.0.1`, 404 `/api`.
- Cần bỏ proxy `/api` bên ngoài để frontend gọi backend local qua dev/preview/nginx proxy.
- Cần thêm biến môi trường API base URL, proxy config, hoặc hướng dẫn deploy frontend/backend cùng domain.

## Bước 1 — Khảo sát trước khi sửa

1. Xác định framework frontend qua `package.json`, config (`vite.config.*`, `next.config.*`, `nuxt.config.*`, `angular.json`, `astro.config.*`, `webpack.config.*`).
2. Xác định backend chạy port nào, bind `127.0.0.1` hay `0.0.0.0`, có prefix `/api` không.
3. Đọc env hiện có (`VITE_API_BASE_URL`, `NEXT_PUBLIC_API_URL`, `.env.local` bị gitignore chưa) và code gọi API (`api.ts`, `axios`, `fetch`).
4. Xác định dev chạy ở đâu, production serve frontend bằng gì (nginx, Vite preview, Next server, Cloudflare, static CDN, aaPanel/PM2).
5. Với dự án mới: thực hiện **Quy tắc bắt buộc với dự án mới** ở trên rồi mới cấu hình.

## Bước 2 — So sánh hai hướng

| Tiêu chí | Proxy call local (`/api` same-origin) | Proxy link ngoài (external URL/edge) |
|---|---|---|
| CORS | Không cần (cùng origin) | Cần allow origin + headers + preflight |
| Mixed content | Không (HTTPS page gọi `/api` HTTPS) | Phải đảm bảo backend URL HTTPS |
| Lộ port backend | Không; chỉ nginx/dev server nội bộ gọi `127.0.0.1` | Có thể lộ public endpoint backend/proxy |
| Dev local | Vite/Next/Vue/Nuxt proxy tới `127.0.0.1:<port>` | Gọi trực tiếp URL public (cần mạng) |
| Production | Nginx location `/api/` hoặc Vite preview/Next rewrites trỏ backend local | Edge (Cloudflare Worker/Origin Rule/API gateway/nginx ngoài) trỏ backend |
| Phù hợp | Backend + frontend cùng server, monorepo, self-host | Static CDN/serverless, backend tách domain/hạ tầng |
| Rủi ro thường gặp | Quên proxy ở production/preview; `localhost` lệch IPv6; upload/WS thiếu cấu hình | CORS sai, mixed content, cache dynamic `/api`, lộ backend, timeout upload |

## Bước 3A — Triển khai Proxy call local

### Frontend base URL

- Không hardcode `http://localhost:<port>` trong code production.
- Dùng đường dẫn tương đối `/api` làm mặc định:
  - Vite/React: `const BASE_URL = String(import.meta.env.VITE_API_BASE_URL ?? '').replace(/\/+$/, '');`
  - Next/khác: đọc env tương ứng; nếu rỗng thì gọi `/api/...`.
- `.env.example`: để trống `VITE_API_BASE_URL=` cho same-origin; thêm biến target proxy nội bộ (ví dụ `VITE_API_PROXY_TARGET=http://127.0.0.1:8000`). Không đưa secret vào biến `VITE_*`/`NEXT_PUBLIC_*` vì mọi biến này lộ trong bundle trình duyệt.
- `.env.local` phải gitignore; production không dùng `http://127.0.0.1:<port>` trong biến public của frontend vì trình duyệt sẽ gọi localhost của người dùng, không phải server.

### Dev proxy theo framework

- **React + Vite**: cấu hình `server.proxy` và `preview.proxy` cho `/api` (xem `references/frameworks.md`). Hỗ trợ `VITE_API_PROXY_TARGET`; dev mặc định backend local port dev, preview production trỏ port backend production nội bộ; `changeOrigin: true`.
- **Next.js**: `rewrites()` trong `next.config.*` cho `/api/:path*` → backend local; kiểm tra cả `next dev` và `next start`.
- **Vue/Vite, Astro, SvelteKit**: dùng proxy của dev server hoặc adapter tương ứng.
- **Nuxt**: `nitro.devProxy` / route rules phù hợp, kiểm tra production server.
- **Angular**: `proxy.conf.json` + `angular.json` `proxyConfig`.
- **CRA/Webpack**: `proxy` trong `package.json` hoặc `src/setupProxy.js`/`devServer.proxy`.
- Chi tiết snippet: đọc `references/frameworks.md` khi cần.

### Production proxy nội bộ

- Nếu frontend serve bằng nginx: thêm `location /api/ { proxy_pass http://127.0.0.1:<backend_port>/api/; proxy_set_header Host $host; proxy_set_header X-Real-IP $remote_addr; proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for; proxy_set_header X-Forwarded-Proto $scheme; ... }`, giữ SPA fallback cho `/`, `/dashboard`, `/admin/*`, `/view/*`, `/s/*`.
- Nếu dùng Vite preview/Next server: cấu hình proxy của server đó trỏ vào backend local; nhớ chỉ hoạt động khi server preview/next đang chạy.
- Bật `client_max_body_size` đủ lớn cho upload (khuyến nghị tối thiểu 50MB hoặc theo chunk size); thêm `Upgrade`/`Connection` nếu có WebSocket; timeout đủ cho upload/convert ảnh lớn.
- Không expose port backend ra Internet nếu chỉ cần proxy nội bộ; giới hạn CORS backend về domain thực tế hoặc không cần CORS.
- Nếu bỏ proxy `/api` bên ngoài (Cloudflare/Proxy Manager): bật proxy local ở origin trước, test trực tiếp `http://127.0.0.1:<frontend_port>/api/...`, sau đó mới gỡ rule `/api` ở edge; giữ rule cũ để rollback tới khi verify xong.

### Kiểm tra bắt buộc

- `curl` qua chính origin frontend (ví dụ `curl -i http://127.0.0.1:5173/api/<health-or-auth>`): không trả HTML SPA, trả đúng JSON backend.
- Đăng nhập/refresh token, upload ảnh/chunk, WebSocket nếu có hoạt động qua proxy.
- Kiểm tra production domain, asset mới, deep link SPA, header cache ảnh nếu có.
- So sánh `127.0.0.1` và `localhost`: backend bind `127.0.0.1` thì proxy target nên dùng `127.0.0.1`; nếu backend bind `::1`/`0.0.0.0` phải khớp.

## Bước 3B — Triển khai Proxy link ngoài

- Cấu hình frontend bằng biến API base URL public (build-time hoặc runtime config): `https://api.example.com` hoặc `https://app.example.com/api` tùy edge.
- Backend/proxy phải public HTTPS; tuyệt đối tránh HTTPS frontend gọi HTTP backend (mixed content bị chặn).
- CORS backend: chỉ allow origin frontend cụ thể; allow `Authorization`, `Content-Type`, method cần thiết; xử lý `OPTIONS` preflight; nếu dùng cookie thì cần `credentials`/`SameSite` đúng (không dùng `allow_origins=["*"]` với credentials).
- Edge/proxy (Cloudflare Worker/Origin Rule/API Gateway/nginx ngoài):
  - Forward path `/api/` đúng backend, giữ header `Host`, `X-Forwarded-For`, `X-Forwarded-Proto`.
  - Không cache dynamic API; cache ảnh/static có hash/immutable riêng theo policy.
  - Nâng body size/timeout cho upload lớn (chunked upload vẫn gửi từng chunk nhưng cần tổng thời gian hoàn tất).
  - Hỗ trợ WebSocket (`Upgrade`, `Connection`) nếu app dùng.
- Static hosting không có proxy dev: đặt API URL lúc build (hoặc config runtime nếu có); kiểm tra trình duyệt thật gọi từ origin production.
- Nếu chọn external proxy vì backend tách domain, vẫn có thể giữ cùng path `/api` để dễ chuyển sang local proxy sau này.

## Chuyển hướng External proxy → Local proxy (nếu được yêu cầu)

1. Backup cấu hình nginx/Cloudflare/Proxy Manager và env frontend hiện tại.
2. Thêm proxy nội bộ ở origin (nginx location `/api/` hoặc Vite preview proxy/Next rewrites) trỏ backend local; test trực tiếp qua `127.0.0.1`.
3. Đổi frontend sang base URL rỗng/relative `/api` (hoặc giữ `VITE_API_BASE_URL` nếu muốn dùng chung domain qua edge); build + restart frontend.
4. Verify origin trực tiếp và domain production; giữ rule external cũ trong thời gian verify; nếu cần rollback chỉ việc bật lại rule/env cũ.
5. Gỡ rule `/api` external, reload edge; verify lại login/upload/đường dẫn con; ghi lại cấu hình vào docs + NodeBase/runbook.

## Anti-patterns cần chặn

- `VITE_API_BASE_URL=http://127.0.0.1:<port>` hoặc `http://localhost` trong build production: trình duyệt user sẽ gọi máy của họ, không phải server.
- Frontend HTTPS gọi backend HTTP hoặc backend LAN IP không truy cập được từ Internet.
- Trộn `localhost`/`127.0.0.1` khiến backend IPv4 không nhận request IPv6.
- Proxy path sai: thiếu/ thừa slash (`/api` -> target `/api`), rewrite làm mất prefix.
- Hardcode token/secret/API key trong `VITE_*`, `NEXT_PUBLIC_*`, code frontend; tất cả biến public đều nằm trong bundle.
- `allow_origins=["*"]` kèm `allow_credentials=True`; CORS được bật nhưng backend không xử lý `OPTIONS`.
- Quên proxy ở production preview/nginx vì chỉ thấy dev server chạy được.
- Gỡ external proxy trước khi bật proxy nội bộ tại origin khiến `/api` trả HTML SPA/404.

## Báo cáo sau khi làm

Luôn báo cáo ngắn:

- Hướng đã chọn (external proxy hay proxy call local) và có hỏi lập trình viên với dự án mới không.
- Biến env đã thêm/sửa (không in giá trị secret).
- File cấu hình đã đổi: framework config, nginx/vhost, `.env.example`, docs.
- Cách test dev + production đã chạy và kết quả.
- Việc cần làm ở edge/deploy nếu còn (ví dụ gỡ rule `/api` Cloudflare, reload nginx).
- Cảnh báo bảo mật/CORS/mixed content còn lại.

Tham khảo thêm: `references/frameworks.md` cho snippet từng framework và nginx.
