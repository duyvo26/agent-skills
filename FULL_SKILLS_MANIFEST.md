# HỆ SINH THÁI KỸ NĂNG DUYVO26 (FULL SKILLS MANIFEST)

> **Tài liệu thống kê bộ kỹ năng DuyVo26 và ecosystem (đã gỡ thư viện mở rộng `vibeforge1111/vibeship-spawner-skills`).**
> Mục đích: Cho phép bất kỳ máy tính mới nào (macOS / Linux) cài đặt và khôi phục 100% bộ kỹ năng này chỉ bằng 1 dòng lệnh duy nhất.

## 🚀 Lệnh Cài Đặt 1 Chạm Cho Máy Mới (1-Line Installer)

Chỉ cần mở Terminal trên máy mới và chạy lệnh sau:

```bash
curl -fsSL https://raw.githubusercontent.com/duyvo26/agent-skills/main/install_all_skills.sh | bash
```

---

## 📊 Thống kê Tổng quan Hệ thống

| STT | Phân Nhóm Kỹ Năng | Số lượng | Nguồn Gốc / Kho Mã Nguồn |
|---|---|---|---|
| 1 | 1. Cốt lõi & Chuẩn hoá Dự án — DuyVo26 Suite (41 Skills) | **41** | https://github.com/duyvo26/agent-skills.git |
| 2 | 2. Quản trị Máy chủ & Triển khai aaPanel / Baota (8 Skills) | **8** | https://github.com/aaPanel/btpanel-skills (Việt hoá) |
| 3 | 3. Thiết kế Giao diện & Anti-Slop Frontend (2 Skills) | **2** | pbakaus/impeccable + Leonxlnx/taste-skill |
| 4 | 4. Tự động hoá Trình chiếu Slide (1 Skill) | **1** | https://github.com/hugohe3/ppt-master.git |
| 5 | 5. Phân tích Đồ thị Kiến trúc Codebase (1 Skill) | **1** | mindsdb/graphify |
| | **TỔNG CỘNG** | **53 Skills** | *(41 đã liệt kê bên dưới; repo hiện có 49 thư mục `skill_*`)* |

---

### 1. Cốt lõi & Chuẩn hoá Dự án — DuyVo26 Suite (41 Skills)

| STT | Tên Kỹ Năng (`name`) | Mã Kích Hoạt (`alias`) | Mô Tả Tóm Tắt |
|---|---|---|---|
| 1 | `9router-integration` | `9router-integration` | Kết nối 9Router (LLM Gateway đa nền tảng - chuẩn OpenAI). Actions: setup, configure, implement, review, fix, optimize. Keywords: 9router,... |
| 2 | `aapanel-management` | `aapanel-management` | Quản trị aaPanel / Baota Panel, Triển khai Ứng dụng (Python, Node.js, Go, Java, Web Tĩnh), Quản lý Reverse Proxy, Di chuyển Supervisor sa... |
| 3 | `ai-rag-workflow` | `ai-rag-workflow` | AI RAG Workflow — LangGraph & Retrieval-Augmented Generation. Actions: setup, configure, implement, review, fix, optimize. Keywords: RAG ... |
| 4 | `api-response-standard` | `api-response-standard` | Chuẩn API Response (Standard API Response Format). Actions: setup, configure, implement, review, fix, optimize. Keywords: ApiSuccess, Api... |
| 5 | `async-task-polling` | `async-task-polling` | Tác vụ Bất đồng bộ & Polling (Standard Async Workflow). Actions: setup, configure, implement, review, fix, optimize. Keywords: background... |
| 6 | `chatbot-architecture` | `chatbot-architecture` | Kiến trúc Chatbot & LLM (Chatbot Architecture Skill). Actions: setup, configure, implement, review, fix, optimize. Keywords: chatbot modu... |
| 7 | `codebase-mapper` | `codebase-mapper` | Codebase Mapper — Phân tích Codebase và Tạo map.md. Actions: setup, configure, implement, review, fix, optimize. Keywords: codebase analy... |
| 8 | `coding-conventions` | `coding-conventions` | Tiêu chuẩn Viết Code & Đặt tên (Coding Conventions). Actions: setup, configure, implement, review, fix, optimize. Keywords: code theo chu... |
| 9 | `dependencies-management` | `dependencies-management` | Quản lý Thư viện (Dependencies Management). Actions: setup, configure, implement, review, fix, optimize. Keywords: packages, requirements... |
| 10 | `docx-to-md-parser` | `docx-to-md-parser` | Parser DOCX to MD — Chuyển đổi báo cáo sang Markdown có cấu trúc. Actions: setup, configure, implement, review, fix, optimize. Keywords: ... |
| 11 | `duyvo26` | `duyvo26` | Bộ sưu tập 30 skill phát triển dự án AI, Kiosk & Bảo mật Máy chủ (FastAPI + AI Engine + Frontend + Kiosk + Server Hardening + Nginx WAF).... |
| 12 | `dynamic-seo-manager` | `dynamic-seo-manager` | Quản lý SEO Động (Dynamic SEO Manager). Actions: setup, configure, implement, review, fix, optimize. Keywords: dynamic SEO, meta tags, in... |
| 13 | `env-configuration` | `env-configuration` | Cấu hình Môi trường (.env & .gitignore). Actions: setup, configure, implement, review, fix, optimize. Keywords: .env, .gitignore, Pydanti... |
| 14 | `execution-rules` | `execution-rules` | Quy tắc Thực thi Bắt buộc (Execution Rules). Actions: setup, configure, implement, review, fix, optimize. Keywords: quy tắc code, code ch... |
| 15 | `frontend-architecture` | `frontend-architecture` | Kiến trúc Frontend & API Setup (React/Vite/TypeScript). Actions: setup, configure, implement, review, fix, optimize. Keywords: frontend a... |
| 16 | `frontend-routing-components` | `frontend-routing-components` | Chia nhỏ Components, Pages & Domain Routing (React Router v6). Actions: setup, configure, implement, review, fix, optimize. Keywords: Rea... |
| 17 | `git-workflow` | `git-workflow` | Git Workflow & Commit Convention. Actions: setup, configure, implement, review, fix, optimize. Keywords: git workflow, branch strategy, c... |
| 18 | `google-oauth-redirect` | `google-oauth-redirect` | Đăng nhập Google OAuth (Redirect Flow). Actions: setup, configure, implement, review, fix, optimize. Keywords: Google OAuth, redirect flo... |
| 19 | `hybrid-app-login` | `hybrid-app-login` | Đăng nhập Hybrid App (Cloud-Sync Polling). Actions: setup, configure, implement, review, fix, optimize. Keywords: hybrid app login, mobil... |
| 20 | `kiosk-system` | `kiosk-system` | Kiến trúc Kiosk Chuyên dụng (Debian/Ubuntu, GNOME Kiosk, Wayland, Chromium Kiosk, Auto-login, Virtual Keyboard, Watchdog, Plymouth Boot L... |
| 21 | `logging-monitoring` | `logging-monitoring` | Logging & Monitoring Chuẩn (Structured Logging). Actions: setup, configure, implement, review, fix, optimize. Keywords: structured loggin... |
| 22 | `nginx-waf-reverse-proxy` | `nginx-waf-reverse-proxy` | Quản trị Nginx Reverse Proxy, Tường lửa WAF, Stream Proxy (TCP/UDP) & Giám sát Phần cứng Proxmox LXC Container (NPM, WAF SOC, IP Grouping... |
| 23 | `openrouter-integration` | `openrouter-integration` | Kết nối OpenRouter (Đa nền tảng AI). Actions: setup, configure, implement, review, fix, optimize. Keywords: OpenRouter, multi-model AI, G... |
| 24 | `payment-polling-sync` | `payment-polling-sync` | Hệ thống Thanh toán Tự động (Polling & Sync). Actions: setup, configure, implement, review, fix, optimize. Keywords: payment system, SePa... |
| 25 | `project-structure` | `project-structure` | DuyVo26 — Cấu trúc Dự án Tiêu chuẩn & Hướng dẫn Phát triển. Actions: setup, configure, implement, review, fix, optimize. Keywords: code t... |
| 26 | `readme-writing` | `readme-writing` | Viết README.md Chuẩn (README Writing Guide). Actions: setup, configure, implement, review, fix, optimize. Keywords: README.md, documentat... |
| 27 | `security-authentication` | `security-authentication` | Bảo mật & Xác thực Toàn diện (Security & Authentication). Actions: setup, configure, implement, review, fix, optimize. Keywords: JWT, bcr... |
| 28 | `server-security-hardening` | `server-security-hardening` | Củng cố & Kiểm tra Bảo mật Toàn diện Máy chủ VPS/Production (Server Security & Hardening). Actions: audit, scan, configure, harden, fix, ... |
| 29 | `wifi-management` | `skill_wifi_management` | Quản lý Kết nối Wi-Fi trên Thiết bị Nhúng & Kiosk Linux (NetworkManager nmcli, Scan, Status, Connect, Disconnect, Touchscreen UI). Action... |
| 30 | `sql-compatibility` | `sql-compatibility` | Viết Mã SQL Đa nền tảng (SQLite & MySQL). Actions: setup, configure, implement, review, fix, optimize. Keywords: SQL, MySQL, SQLite, para... |
| 31 | `zalo-bot` | `zalo-bot` | Cấu hình & vận hành Zalo Bot (webhook, lấy Zalo ID, phân quyền, lưu lịch sử chat). Actions: setup, configure, implement, review, fix, opt... |
| 32 | `develop-docs` | `skill_develop_docs` | Bộ tài liệu phát triển chuẩn cho mọi dự án: AGENTS.md, PROJECT_STATUS.md, TASKS.md, ROADMAP.md, CHANGELOG.md, KNOWN_ISSUES.md và docs/ (ARCHITECTURE, TECHNICAL_SPECIFICATION, DATABASE, API_DOCUMENTATION, DEVELOPMENT_GUIDE, DEPLOYMENT). |
| 33 | `no-bot-attribution` | `skill_no_bot_attribution` | Cấm mọi dấu vết bot/AI trong commit, author, committer, PR description và lịch sử Git. Không Co-authored-by bot, không footer "Generated with", không attribution AI. |
| 34 | `wp-post-with-images` | `skill_wp_post_with_images` | Viết/viết lại bài WordPress: chuẩn nội dung kỹ thuật (>=600 từ, >=5 h2), code block có nút Copy và syntax tinting, tìm ảnh minh hoạ bằng DuckDuckGo Images theo chủ đề, lọc watermark/bản quyền, chuẩn hoá 16:9, đặt tên file SEO, gán featured image qua media_handle_sideload và WP-CLI. |
| 35 | `app-test-verify` | `skill_app_test_verify` | Kiểm tra MỌI loại ứng dụng (web, WordPress, API, desktop, mobile) sau khi sửa bằng CLI + DOM/API metrics: HTTP status, cache header, gzip, page cache, DOM metrics qua Playwright (không cần ảnh), clipboard test, mobile overflow, WP-CLI health check. Chụp màn hình khi cần (window-only/headless), đọc bằng OCR MCP hoặc subagent vision. |
| 36 | `cloudflare-workers-deploy` | `skill_cloudflare_workers_deploy` | Deploy FULL-STACK lên Cloudflare Workers: static assets + API TypeScript (Hono) + D1 + R2 + JWT cookie auth. Tạo D1/R2/secret, migration schema và migration DỮ LIỆU từ server cũ (row-level verify), D1 không cho BEGIN/COMMIT, 50 query/invocation, PBKDF2 vượt 10ms CPU, bẫy Tailwind v4 cascade layers làm mất padding/mx-auto, `_headers` nối quy tắc, asset >25 MiB, mã lỗi 10042/10085/1102/EPERM. |
| 37 | `flutter-ios-device-deploy` | `skill_flutter_ios_device_deploy` | Build/cài/chạy app Flutter lên iPhone thật: build release, verify version+build bằng PlistBuddy/devicectl, tránh treo (devicectl cài im lặng, `flutter run` resident, `tail` buffer, 2 lệnh cùng device), lỗi tin cậy `error 3`, fvm `engine.stamp` cần quyền ngoài sandbox; kèm ARKit 4K `recommendedVideoFormatFor4KResolution` (tắt sceneDepth/LiDAR) và autofocus qua AVCaptureDevice. |
| 38 | `web-vr-gui` | `web-vr-gui` | Hướng dẫn code GUI VR cho web: Cardboard stereo viewport vuông bo góc, barrel pre-distortion + chromatic/vignette, căn tâm 2 mắt, camera eye-level, loading/menu/panel VR, WebView gyro native/bridge, Service Worker cache model 3D, test CDP trên máy thật. |
| 39 | `wifi-marketing` | `skill_wifi_marketing` | Cấu hình WiFi marketing (captive portal quảng cáo) trên router OpenWrt đời thấp (18.06 / ar71xx/tiny, 4MB flash) không cần cài gói thêm: đổi SSID tiếng Việt, sửa WAN, splash đồng bộ website (logo/ảnh/sản phẩm), nút kết nối cuối trang tự mở URL đích, tương thích iPhone + Android, tự khôi phục sau reboot/firewall restart. |
| 40 | `openwrt-firmware-edit` | `skill_openwrt_firmware_edit` | Chỉnh sửa trực tiếp file `.bin` OpenWrt (TP-Link factory v1 / squashfs): tách kernel+rootfs, thêm uci-defaults/wireless/shadow để LAN mặc định `192.168.2.1`, WiFi bật sẵn, mật khẩu SSH, tắt IPv6; repack squashfs xz, cập nhật `rootfs_length` trong header, flash qua SSH `mtd`; kèm ảnh `.bin` mẫu v9 đã chỉnh (`files/`) và scripts. |
| 41 | `adb-wifi-qr` | `skill_adb_wifi_qr` | Tạo QR `WIFI:T:ADB;S:studio-...;P:...;;` và kết nối ADB Wi-Fi Android 11+: show ảnh QR trực tiếp trong OpenCode (browser file preview, không mở Preview/app ngoài), watcher mDNS tự `adb pair`/`adb connect`; kèm scripts `gen_adb_qr.py`, `qr_pair_watcher.py`. |

### 2. Quản trị Máy chủ & Triển khai aaPanel / Baota (8 Skills)

| STT | Tên Kỹ Năng (`name`) | Mã Kích Hoạt (`alias`) | Mô Tả Tóm Tắt |
|---|---|---|---|
| 1 | `bt-go-project-deploy` | `bt-go-project-deploy` | > |
| 2 | `bt-html-project-deploy` | `bt-html-project-deploy` | > |
| 3 | `bt-java-project-deploy` | `bt-java-project-deploy` | > |
| 4 | `bt-node-project-deploy` | `bt-node-project-deploy` | > |
| 5 | `bt-python-project-deploy` | `bt-python-project-deploy` | > |
| 6 | `bt-reverse-proxy` | `bt-reverse-proxy` | > |
| 7 | `bt-website-troubleshoot` | `bt-website-troubleshoot` | > |
| 8 | `btpanel` | `btpanel` | Skill quản lý aaPanel / Baota Panel, cho phép AI Agent tương tác với các tính năng của bảng điều khiển để quản lý website, tập tin, cơ sở... |

### 3. Thiết kế Giao diện & Anti-Slop Frontend (2 Skills)

| STT | Tên Kỹ Năng (`name`) | Mã Kích Hoạt (`alias`) | Mô Tả Tóm Tắt |
|---|---|---|---|
| 1 | `impeccable` | `impeccable` | Use when the user wants to design, redesign, shape, critique, audit, polish, simplify, harden, animate, or otherwise improve a frontend i... |
| 2 | `design-taste-frontend` | `taste-skill` | >- |

### 4. Tự động hoá Trình chiếu Slide (1 Skill)

| STT | Tên Kỹ Năng (`name`) | Mã Kích Hoạt (`alias`) | Mô Tả Tóm Tắt |
|---|---|---|---|
| 1 | `ppt-master` | `ppt-master` | > |

### 5. Phân tích Đồ thị Kiến trúc Codebase (1 Skill)

| STT | Tên Kỹ Năng (`name`) | Mã Kích Hoạt (`alias`) | Mô Tả Tóm Tắt |
|---|---|---|---|
| 1 | `graphify` | `graphify` | Use for any question about a codebase, its architecture, file relationships, or project content — especially when graphify-out/ exists, w... |

