---
name: duyvo26
description: "Bộ sưu tập 49 skill cốt lõi DuyVo26 & bộ ecosystem (aaPanel + Impeccable + TasteSkill + PPT Master + Graphify) — FastAPI + AI Engine + Frontend + Kiosk + Server Hardening + Nginx WAF + Cloudflare Deploy + ESP32/Mobile BLE + Frontend-Backend Proxy + OpenProject Project Setup + Web VR GUI + WiFi Marketing OpenWrt + OpenWrt Firmware Edit + ADB Wi-Fi QR Pairing. Actions: setup project, init skill, load skill, use skill, deploy, chuan hoa code, install all skills, chuẩn hoá dự án, standardize project, ssh vault, ssh server inventory. Keywords: code theo chuẩn, chuẩn hoá code, standards, comment, docstring, duyvo26, DuyVo26, skill collection, skill hub, project architecture, AI project, kiosk, wifi, wifi marketing, captive portal, openwrt, openwrt firmware edit, sua file bin, patch .bin, squashfs, tplink header, splash quảng cáo, server security, hardening, nginx waf, reverse proxy, aapanel, cloudflare, cloudflare workers, deploy web, static assets, wrangler, impeccable, tasteskill, install_all_skills, nodebase mcp, mcp-first, ssh knowledge base, esp32, esp32 mobile, ble gatt, corebluetooth, bluetoothgatt, iot, frontend backend proxy, vite proxy, next rewrites, CORS, same-origin /api, openproject, openproject mcp, quy trình, tiến độ, workflow, web vr gui, vr web, cardboards, stereo vr, barrel distortion, lens distortion, loading vr, vr menu, vr panel, webxr, adb wifi qr, qr pairing, wireless debugging, adb pair, adb connect, mdns"
argument-hint: "[setup|init|help|install-all] [skill-name]"
metadata:
  author: duyvo26
  version: "1.18.0"
---

# Skill: DuyVo26 — Bộ sưu tập 48 Skill Cốt Lõi & Ecosystem Skills

## Mô tả

Tổng hợp 49 skill cốt lõi phát triển dự án AI, hệ thống Kiosk, Tường lửa Nginx WAF, aaPanel Management và Bảo mật Máy chủ Production (FastAPI + AI Engine + Frontend + Kiosk System + Server Hardening + Nginx Proxy Manager WAF + aaPanel + WiFi Marketing OpenWrt + OpenWrt Firmware Edit + ADB Wi-Fi QR Pairing) cùng các bộ skill ecosystem (aaPanel/Baota, Impeccable, TasteSkill Anti-Slop, PPT Master, Graphify).

Hỗ trợ tự động thiết lập và cài đặt trọn bộ sang bất kỳ máy tính mới nào qua 1 dòng lệnh duy nhất.

## Kích hoạt (Triggers)

Khi người dùng yêu cầu hoặc đề cập đến bất kỳ chủ đề nào sau đây, AI **PHẢI** load skill con tương ứng trước khi code:

### Cách sử dụng

Mỗi skill con được gọi bằng:
```
skill: <name>
```
(Ví dụ: `skill: ai-rag-workflow`, `skill: server-security-hardening`)

### Quy tắc Toàn cục (áp dụng TRƯỚC mọi skill)

| name | Quy tắc |
|------|---------|
| skill: nodebase-mcp | **SSH/hạ tầng: MCP-first.** Nếu MCP server `nodebase` đã kết nối (có tool `ssh_search` / `ssh_list_servers`) → dùng MCP làm kho tri thức chính (tìm, đọc, nạp, báo cáo). Nếu chưa có MCP → fallback theo prompt cũ: `skill: nodebase-mcp`, `prompts/agent-prompt.md`, `.ssh-vault/` + `skill: ssh-server-inventory`, REST/CLI local không token; sau đó hướng dẫn bật MCP config cho lần sau. |

### Danh mục Skill

#### Nhóm AI & RAG
| Stt | name | Khi nào dùng |
|-----|------|--------------|
| 1 | skill: ai-rag-workflow | RAG workflow, LangGraph, retrieval, grading document, token management |
| 2 | skill: chatbot-architecture | LLM init, prompt management, agent, chatbot module structure |
| 3 | skill: openrouter-integration | OpenRouter, multi-model AI (GPT, Claude, Gemini, Llama) |
| 4 | skill: 9router-integration | 9Router LLM Gateway, combo model, stream SSE, fallback 3 tầng |
| 5 | skill: zalo-bot | Zalo Bot config & ops: webhook, Zalo ID, RBAC, chat history |
| 6 | skill: docx-to-md-parser | DOCX → Markdown, heading extraction, document ingestion |

#### Nhóm Xác thực, Môi trường & Bảo mật Máy chủ
| Stt | name | Khi nào dùng |
|-----|------|--------------|
| 7 | skill: env-configuration | .env, .gitignore, Pydantic Settings, secrets |
| 8 | skill: sql-compatibility | Raw SQL, MySQL, SQLite, parameter binding, SQL injection |
| 9 | skill: dependencies-management | Packages: FastAPI, LangGraph, JWT, zustand, zod |
| 10 | skill: security-authentication | JWT, bcrypt, RBAC, OAuth, security checklist |
| 11 | skill: server-security-hardening | Củng cố an ninh máy chủ, Nginx chặn .db/.env, UFW, Fail2ban, JWT secret rotation, PHP hardening |
| 12 | skill: google-oauth-redirect | Google OAuth login via Backend Redirect |
| 13 | skill: hybrid-app-login | Mobile app login (Flutter/React Native) via WebView + Polling |

#### Nhóm Tác vụ & Thanh toán
| Stt | name | Khi nào dùng |
|-----|------|--------------|
| 14 | skill: async-task-polling | Background Tasks + Polling cho tác vụ AI nặng |
| 15 | skill: payment-polling-sync | SePay, bank transaction auto sync, polling |

#### Nhóm Frontend
| Stt | name | Khi nào dùng |
|-----|------|--------------|
| 16 | skill: frontend-architecture | API setup, JWT Interceptor, Axios, frontend structure |
| 17 | skill: frontend-routing-components | React Router v6, domain routing, lazy loading, ProtectedRoute |
| 18 | skill: dynamic-seo-manager | Dynamic SEO, meta tags, index.html, link sharing |
| 44 | skill: web-vr-gui | Hướng dẫn thiết kế & code GUI VR cho web (Cardboard / stereo side-by-side): viewport vuông bo góc, barrel pre-distortion + chromatic aberration + vignette, căn tâm 2 mắt theo thấu kính, camera eye-level theo phòng, loading/menu/panel VR đẹp và tối ưu, WebView gyro native/bridge, Service Worker cache model 3D, debug CDP trên máy thật |

#### Nhóm Code Standards & Documentation
| Stt | name | Khi nào dùng |
|-----|------|--------------|
| 19 | skill: coding-conventions | Naming, type hinting, docstring, no emoji |
| 20 | skill: git-workflow | Branch strategy, conventional commits, git commands |
| 21 | skill: execution-rules | 11 rules: Router, Service, File Splitting, UI Contrast, Unified Auth, Cache Busting |
| 22 | skill: readme-writing | README.md 7-section structure |
| 23 | skill: logging-monitoring | Structured logging, RotatingFileHandler, no print |
| 24 | skill: api-response-standard | ApiSuccess/ApiError, global exception handler |
| 25 | skill: codebase-mapper | Codebase analysis, map.md, header documentation |

#### Nhóm Hạ tầng, Mạng & Bảo mật Máy chủ (Infrastructure & Server Security)
| Stt | name | Khi nào dùng |
|-----|------|--------------|
| 26 | skill: server-security-hardening | Củng cố & kiểm tra bảo mật VPS/Production, UFW, Fail2ban, chống lộ .env, app.db, secret rotation |
| 27 | skill: nginx-waf-reverse-proxy | Quản trị Nginx Reverse Proxy, Tường lửa WAF, SOC Live World Map, Stream Proxy IP Grouping, Giám sát phần cứng Proxmox LXC & Docker |
| 28 | skill: ssh-no-hang | Tránh treo SSH khi chạy tác vụ dài: detach (nohup+setsid+disown), kill theo PID, poll bounded, readiness HTTP |
| 29 | skill: aapanel-management | Quản trị aaPanel / Baota Panel, triển khai Python/Node/Go/Java, di chuyển Supervisor sang Python Project, sửa lỗi 502, fix bug core aaPanel |
| 40 | skill: nodebase-mcp | Kho tri thức SSH local qua MCP `nodebase`: ssh_search, server/node/service/note, connection profile, report change; fallback prompt + `.ssh-vault/` khi chưa có MCP |

#### Nhóm Deploy & Hosting (Cloudflare, CDN)
| Stt | name | Khi nào dùng |
|-----|------|--------------|
| 35 | skill: cloudflare-workers-deploy | Deploy FULL-STACK lên Cloudflare Workers: static assets + Hono API + D1 + R2 + JWT cookie auth (free tier); migration dữ liệu từ server cũ có verify từng dòng; bẫy D1 (không BEGIN/COMMIT, 50 query/invocation), PBKDF2 > 10ms CPU, Tailwind v4 cascade layers mất padding/mx-auto, mã lỗi 10042/10085/1102/EPERM |

#### Nhóm Kiosk & Hệ thống Thiết bị (Hardware & Kiosk System)
| Stt | name | Khi nào dùng |
|-----|------|--------------|
| 30 | skill: kiosk-system | Kiosk chuyên dụng, Wayland, Chromium Kiosk, Auto-login, Virtual Keyboard, Watchdog |
| 31 | skill: wifi-management | Quản lý kết nối Wi-Fi qua NetworkManager (nmcli), scan, status, connect, disconnect, touch UI |
| 38 | skill: esp32-rig-control | Kết nối & điều khiển ESP32 OpenPano rig (BLE v2, servo T 180° / B 360°), flash arduino-cli 115200, protocol #seq, test servo, troubleshoot |
| 39 | skill: ble-connection | Code kết nối Bluetooth BLE iOS (CoreBluetooth) ↔ ESP32 (GATT server), notify/write, seq-id, timeout, pitfall SwiftUI MainActor |
| 41 | skill: esp32-mobile-link | Chọn công nghệ & code kết nối ESP32 ↔ điện thoại cho cả 2 phía: firmware ESP32 (Arduino-ESP32 core 4.x `BLE.h`, NimBLE, arduino-cli) và mobile (iOS CoreBluetooth Swift 6, Android BluetoothGatt Kotlin, Flutter, React Native); BLE GATT seq-id, Wi-Fi SoftAP/WebSocket/MQTT, auto-reconnect, loading UX, failsafe, sụt áp servo |
| 42 | skill: frontend-backend-proxy | Hướng dẫn frontend React/Vite, Next.js, Vue, Nuxt, Angular, Astro kết nối backend qua proxy (dev/preview/nginx/Cloudflare); dự án mới hỏi chọn proxy link ngoài hay proxy call local; xử lý CORS, mixed content, same-origin `/api`, `VITE_API_BASE_URL`/`VITE_API_PROXY_TARGET` |
| 45 | skill: wifi-marketing | Cấu hình WiFi marketing (captive portal quảng cáo) trên router OpenWrt đời thấp (18.06 / ar71xx/tiny, 4MB flash) không cần cài gói thêm: đổi SSID tiếng Việt, sửa WAN, splash đồng bộ website (logo/ảnh/sản phẩm), nút kết nối cuối trang tự mở URL đích, tương thích iPhone + Android (CNA / generate_204), tự khôi phục sau reboot/firewall restart |
| 46 | skill: openwrt-firmware-edit | Chỉnh sửa thẳng file `.bin` OpenWrt (TP-Link v1 factory / squashfs) trước khi flash: tách rootfs, thêm `/etc/uci-defaults` + `/etc/config/wireless` + `/etc/shadow` để mặc định LAN `192.168.2.1`, bật WiFi sẵn SSID tiếng Việt, đặt mật khẩu SSH, tắt IPv6; repack squashfs xz, cập nhật `rootfs_length` trong header, flash qua SSH `mtd` (kèm file `.bin` mẫu v9 + scripts) |
| 47 | skill: adb-wifi-qr | Tạo mã QR chuẩn `WIFI:T:ADB;S:studio-...;P:...;;` và kết nối ADB Wi-Fi tới máy Android (Android 11+ Wireless debugging): show ảnh QR trực tiếp trong OpenCode bằng browser file preview (không mở Preview/app ngoài), watcher mDNS tự `adb pair` + `adb connect`; kèm scripts `gen_adb_qr.py`, `qr_pair_watcher.py` |

#### Nhóm WordPress & Nội dung (CMS & Content)
| Stt | name | Khi nào dùng |
|-----|------|--------------|
| 33 | skill: wp-post-with-images | Viết/viết lại bài WordPress, chèn code block có nút Copy, tìm ảnh DuckDuckGo theo chủ đề, lọc watermark, chuẩn hoá 16:9, gán featured image qua WP-CLI |
| 34 | skill: app-test-verify | Kiểm tra MỌI loại ứng dụng (web, WordPress, API, desktop, mobile) bằng CLI + DOM/API metrics; chụp ảnh khi cần (window-only/headless), đọc bằng OCR MCP hoặc subagent vision |

#### Skill Nền tảng
| Stt | name | Khi nào dùng |
|-----|------|--------------|
| 32 | skill: project-structure | Cấu trúc thư mục chuẩn, sơ đồ tổng thể, hướng dẫn khởi chạy. Luôn load skill này đầu tiên trên mọi dự án mới. |

#### Nhóm Chuẩn Hoá & Vận Hành Dự án
| Stt | name | Khi nào dùng |
|-----|------|--------------|
| 36 | skill: project-standardize | Chuẩn hoá dự án toàn diện one-shot: cấu trúc, convention, env/secret, SSH vault, docs, version, git hygiene (trigger "chuẩn hoá dự án", "chuẩn hoá all") |
| 37 | skill: ssh-server-inventory | Lưu & đọc thông tin SSH server theo dự án (vault mã hoá AES-256-GCM), local-only, không commit/push/upload (trigger "chuẩn hoá ssh server") |
| 43 | skill: openproject-project-setup | Kết nối dự án với OpenProject 18+ (API/MCP), tạo project, cấu hình status/type/workflow, progress tracking, version/milestone, thành viên/role; agent tạo/cập nhật work package qua MCP (trigger "kết nối OpenProject", "cấu hình quy trình", "cấu hình tiến độ") |

## Quy tắc NodeBase MCP-first cho SSH / Hạ tầng

Thứ tự bắt buộc khi làm việc với server SSH, node, service, deploy hoặc ghi chú vận hành:

1. **Kiểm tra MCP trước**: nếu danh sách tool có `ssh_search` / `ssh_list_servers` → MCP server `nodebase` đã sẵn sàng. Load `skill: nodebase-mcp` và làm việc qua MCP:
   - `ssh_search` / `ssh_list_servers` để tìm; `ssh_get_server`, `ssh_get_node`, `ssh_get_connection_profile`, `ssh_get_server_documentation`, `ssh_get_related_nodes` để đọc.
   - Thiếu server/node/service trong KB → nạp bằng `ssh_create_server`, `ssh_create_node`, `ssh_add_service`, `ssh_add_note` (chỉ dữ liệu đã xác minh).
   - Sau thay đổi thực tế → `ssh_report_change`; ghi runbook/cảnh báo → `ssh_add_note`.
   - Không bao giờ đưa private key/password/secret qua MCP.
2. **Chưa có MCP → fallback theo prompt cũ**:
   - Đọc thông tin SSH của dự án trong `.ssh-vault/` bằng `skill: ssh-server-inventory` (`scripts/ssh_vault.py list/get`), hoặc dùng REST local `http://127.0.0.1:8787` (loopback không cần token) / CLI `nodebase`.
   - Làm theo quy trình SSH thường (`skill: ssh-no-hang`) và giữ nguyên các quy tắc an toàn cũ.
   - Sau khi phát hiện server/node/service mới → lưu lại vào `.ssh-vault/` (nếu dự án có vault) và hướng dẫn người dùng cấu hình MCP (`Copy MCP config` trên tray NodeBase / trang Tài liệu MCP); khi MCP đã kết nối thì nạp dữ liệu vào MCP.
3. **MCP-first, prompt là fallback**: khi MCP đã có, không đọc `.ssh-vault/` thay thế cho MCP; ngược lại khi chưa có MCP thì không bị chặn — cứ làm theo prompt/vault như trước, không tự bịa dữ liệu KB.

## Hệ sinh thái Kỹ năng & Cài đặt Máy Mới

Bên cạnh 49 skill cốt lõi của DuyVo26, bộ cài còn đồng bộ 12 skill ecosystem:
- **aaPanel / Baota Suite (8 skills)**: Quản trị và triển khai ứng dụng server aaPanel.
- **Frontend Design & Anti-Slop (2 skills)**: `impeccable` (v4.8.0) và `taste-skill` (v2 - Awwwards Art Direction).
- **Thuyết trình Slide AI (1 skill)**: `ppt-master`.
- **Đồ thị Codebase (1 skill)**: `graphify` (v0.9.97).

👉 Chi tiết toàn bộ danh mục được lưu tại: [`FULL_SKILLS_MANIFEST.md`](FULL_SKILLS_MANIFEST.md)

### 🚀 Lệnh Cài Đặt 1 Chạm Cho Máy Mới (1-Line Installer)
Để nhân bản và cài đủ 100% bộ skill này sang máy tính khác (macOS / Linux):
```bash
curl -fsSL https://raw.githubusercontent.com/duyvo26/agent-skills/main/install_all_skills.sh | bash
```

## Kinh nghiệm thực chiến (Lessons Learned)

Cập nhật từ các lần deploy thật (12/2026, dự án `3D_MoHinhNha`). Mỗi mục là một bẫy đã gặp
và cách xử lý đã kiểm chứng — đọc trước khi deploy web tĩnh / dữ liệu nặng lên Cloudflare.

### Cloudflare Workers Static Assets

1. **25 MiB/file là giới hạn cứng** (không phải 25 MB). Nén gzip/brotli gần như không cứu
   được dữ liệu nhị phân (PLY, LAS, GLB, ảnh nén sẵn). Cách đúng: chia thành phần < 20 MiB
   trong thư mục **content-addressed** `parts/<sha256-12>/` → được cache
   `immutable`, đổi dữ liệu là tự bust cache, không cần purge tay.
2. **Đừng dò manifest lúc chạy** (`fetch('...manifest.json')`): 404 vẫn hiện lỗi đỏ trong
   console và tốn 1 RTT. Build nên **nhúng danh sách phần vào index.html**
   (`window.__SCENE_PARTS__`); local không build thì không có biến → tải file đơn như cũ.
3. **Blob URL không có đuôi file**: nhiều thư viện (gaussian-splats-3d, GLTFLoader…)
   đoán định dạng theo extension nên báo `File format not supported`. Phải truyền
   `format` tường minh (vd. `SceneFormat.Ply`). Lỗi này chỉ lộ khi chạy thật, không lộ
   khi đọc code — luôn test bằng browser headless, không chỉ curl.
4. **`_headers` KHÔNG ghi đè khi nhiều quy tắc cùng khớp** — Cloudflare **nối** giá trị
   của cùng header (`max-age=600, must-revalidate, public, max-age=2592000`). Giữ các quy
   tắc rời nhau: chỉ khai báo cho tài nguyên bất biến (`/libs/*`, `parts/*`), để
   HTML/JS/CSS dùng mặc định `public, max-age=0, must-revalidate`.
5. **`/index.html` trả 307 về `/`** với `html_handling` mặc định — đúng thiết kế, không
   phải lỗi; deep link vẫn 200 nhờ `not_found_handling: "single-page-application"`.
6. **Kiểm tra 4 tầng, không cần tài khoản**: `npm run build` → `verify` (kích thước, số
   file, hash) → `wrangler deploy --dry-run` ("Read N files from the assets directory")
   → `wrangler dev` + `curl -I` cho header → headless Chrome đọc DOM/console
   (`window.__viewer.splatMesh.getSplatCount()`), không cần ảnh (nếu cần thì chụp headless, đọc bằng OCR/vision).
7. **Sandbox/CI chặn ghi `$HOME`** → `HOME=$PWD/_tmp/home XDG_CONFIG_HOME=$PWD/_tmp/home/.config`
   (wrangler ghi `~/Library/Preferences/.wrangler`). macOS **không có lệnh `timeout`**
   (dùng `gtimeout` hoặc chạy nền + poll có giới hạn).
8. **Giữ đúng shell khi kiểm header**: BSD `awk` trên macOS **không hỗ trợ `IGNORECASE`**
   → `grep -i` thay vì `awk 'BEGIN{IGNORECASE=1}'`, nếu không sẽ tưởng header biến mất.

### Quy trình chuẩn hoá trước khi deploy

- Tách **nguồn** (audio/video nặng, tools, tài liệu) khỏi **thứ đưa lên CDN**: build ra
  `dist/` chỉ chứa file web, gitignore `dist/`.
- Build phải **fail** khi vượt giới hạn (25 MiB/file, 20.000 file) thay vì để Cloudflare
  từ chối lúc deploy.
- Script kiểm tra dùng chung (`scripts/lib/*`) cho cả build và verify để không lệch logic.
- Ghi rõ phương án dự phòng trong tài liệu: file quá lớn → R2 + `?scene=<url>` / custom
  domain, R2 còn hỗ trợ `Range` cho video seek.

## Quy tắc

1. Khi nhận được yêu cầu thuộc bất kỳ chủ đề nào trong danh mục trên, AI **PHẢI** gọi skill con tương ứng trước.
2. Luôn load **skill: project-structure** đầu tiên khi làm việc với dự án mới.
3. Có thể load nhiều skill cùng lúc nếu yêu cầu liên quan đến nhiều chủ đề.
4. **Branch Guard (Git):** Trước khi đọc/sửa code trong repo Git, phải kiểm tra nhánh (`git branch -a`, branch hiện tại). Nếu có nhánh `develop` hoặc `dev`, phải **hỏi kỹ người dùng** chọn nhánh trước khi tiếp tục; không mặc định dùng `main`/`master`.
5. **NodeBase MCP-first:** làm việc SSH/hạ tầng phải ưu tiên MCP `nodebase` nếu đã kết nối; nếu chưa có MCP thì fallback prompt + `.ssh-vault/` như cũ (xem mục "Quy tắc NodeBase MCP-first cho SSH / Hạ tầng"), rồi hướng dẫn cấu hình MCP cho lần sau.
