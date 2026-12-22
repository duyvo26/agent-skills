# Snippets cấu hình proxy theo framework

Ghi chú: các ví dụ dưới đây là mẫu tham khảo; khi áp dụng vào dự án phải đọc config hiện có, giữ hành vi cũ nếu chưa có yêu cầu chuyển hướng, kiểm tra port backend thật và không đưa secret vào biến public.

## React + Vite (dev + preview)

`.env.example`:

```bash
# De trong de frontend goi /api same-origin
VITE_API_BASE_URL=
# Target backend cho proxy noi bo cua Vite
VITE_API_PROXY_TARGET=http://127.0.0.1:8000
```

`frontend/services/api.ts`:

```ts
const BASE_URL = String(import.meta.env.VITE_API_BASE_URL ?? '').replace(/\/+$/, '');
```

`vite.config.ts`:

```ts
import path from 'path';
import { defineConfig, loadEnv } from 'vite';
import react from '@vitejs/plugin-react';

export default defineConfig(({ mode }) => {
  const env = loadEnv(mode, '.', '');
  const apiProxyTarget =
    env.VITE_API_PROXY_TARGET ||
    (mode === 'development' ? 'http://127.0.0.1:8000' : 'http://127.0.0.1:51636');
  const apiProxy = {
    '/api': { target: apiProxyTarget, changeOrigin: true },
  };
  return {
    server: { port: 5173, host: '0.0.0.0', proxy: apiProxy },
    preview: { port: 5173, host: '0.0.0.0', proxy: apiProxy },
    plugins: [react()],
    resolve: { alias: { '@': path.resolve(__dirname, '.') } },
  };
});
```

Kiểm tra: `curl -i http://127.0.0.1:5173/api/auth/me` phải trả JSON 401/200 từ backend, không trả HTML `index.html`.

## Next.js

`next.config.js`/`next.config.mjs`:

```js
/** @type {import('next').NextConfig} */
const nextConfig = {
  async rewrites() {
    const target = process.env.API_PROXY_TARGET || 'http://127.0.0.1:8000';
    return [
      { source: '/api/:path*', destination: `${target}/api/:path*` },
    ];
  },
};
export default nextConfig;
```

Client dùng relative `fetch('/api/...')` hoặc `NEXT_PUBLIC_API_BASE_URL` rỗng; nhớ rewrites chạy cả `next dev` và `next start`.

## Vue 3 + Vite / Svelte + Vite / Astro

Dùng chung pattern `server.proxy` (và `preview.proxy` nếu preview):

```ts
const target = process.env.VITE_API_PROXY_TARGET || 'http://127.0.0.1:8000';
export default {
  server: { proxy: { '/api': { target, changeOrigin: true } } },
  preview: { proxy: { '/api': { target, changeOrigin: true } } },
};
```

Astro dùng `vite.server.proxy` trong `astro.config.mjs`.

## Nuxt 3

`nuxt.config.ts`:

```ts
export default defineNuxtConfig({
  nitro: {
    devProxy: {
      '/api': { target: 'http://127.0.0.1:8000/api', changeOrigin: true },
    },
  },
});
```

Production dùng Nitro route rules hoặc reverse proxy nội bộ (nginx) trỏ `/api/` về backend local; không đặt `127.0.0.1` trong biến public của client.

## Angular

`proxy.conf.json`:

```json
{
  "/api": {
    "target": "http://127.0.0.1:8000",
    "secure": false,
    "changeOrigin": true
  }
}
```

`angular.json` thêm `"proxyConfig": "proxy.conf.json"` trong `serve.options`; production dùng nginx `location /api/`.

## CRA / Webpack dev server

`src/setupProxy.js` (CRA):

```js
const { createProxyMiddleware } = require('http-proxy-middleware');
module.exports = function (app) {
  app.use('/api', createProxyMiddleware({
    target: process.env.API_PROXY_TARGET || 'http://127.0.0.1:8000',
    changeOrigin: true,
  }));
};
```

Webpack config: `devServer.proxy: { '/api': { target, changeOrigin: true } }`.

## Nginx nội bộ cho production (same-origin)

```nginx
server {
    listen 80;
    server_name view360.example.com;

    # Frontend SPA (Vite preview / static dist) hoặc root tĩnh
    location / {
        proxy_pass http://127.0.0.1:5173;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection "upgrade";
    }

    # Proxy nội bộ sang backend local - không cần CORS
    location /api/ {
        proxy_pass http://127.0.0.1:51636/api/;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        client_max_body_size 50m;
        proxy_read_timeout 300s;
    }
}
```

Sau khi sửa: `nginx -t && nginx -s reload`; test `curl -i http://127.0.0.1/api/auth/me`.

## External proxy (Cloudflare/API Gateway/nginx ngoài)

- Frontend env/build: `VITE_API_BASE_URL=https://api.example.com`.
- Backend CORS (ví dụ FastAPI):

```python
app.add_middleware(
    CORSMiddleware,
    allow_origins=["https://app.example.com"],
    allow_credentials=False,
    allow_methods=["*"],
    allow_headers=["*"],
)
```

- Edge proxy: route `/api/` → backend HTTPS; forward `Host`, `X-Forwarded-For`, `X-Forwarded-Proto`; bật WebSocket nếu cần; không cache dynamic API; body/timeout đủ lớn cho upload.
- Không dùng `allow_origins=["*"]` cùng `allow_credentials=True`; không lưu secret trong frontend.
