# OpenCode Plugins Inventory & Reinstall Guide

Danh sách các plugin đang dùng trong OpenCode (`~/.config/opencode/opencode.json`), kèm phiên bản tham chiếu, cách cài lại trên máy mới và các plugin cũ đã gỡ bỏ.

> **Bảo mật:** Không lưu API key, token, mật khẩu hay URL/IP nội bộ từ `opencode.json`, `service.json`, `secrets/` hoặc `auth.json` trong file này. Danh sách MCP server đi kèm xem tại [MCP.md](../../MCP.md).

---

## 1. Bảng tổng hợp plugin đang dùng

| Plugin ID | Package / Nguồn | Phiên bản tham chiếu | Chức năng chính |
|---|---|---|---|
| `loop-guard` | `./plugins/loop-guard` (local) | `local` | Tự chặn lệnh shell lặp lỗi lần thứ 3 giống hệt trong cùng session (TTL 1 giờ) — mã nguồn tại [plugins/loop-guard/index.ts](plugins/loop-guard/index.ts) |
| `opencode-skills-collection` | `opencode-skills-collection` (npm) | `5.0.9` | Nạp và quản lý bộ sưu tập skill mở rộng cho OpenCode |
| `opencode-ssh` | `opencode-plugin-ssh` (npm) | `0.3.0` | Hỗ trợ thao tác SSH cho OpenCode |
| `plannotator` | `@plannotator/opencode` (npm) | `0.29.49` | Hỗ trợ duyệt/chú thích kế hoạch trực quan trước khi thực thi |

---

## 2. Snippet tham chiếu trong `~/.config/opencode/opencode.json`

Chỉ giữ mảng `plugins` (không kèm `provider`, API key hay header xác thực):

```json
{
  "plugins": [
    "./plugins/loop-guard",
    "opencode-skills-collection",
    "opencode-plugin-ssh",
    "@plannotator/opencode"
  ]
}
```

---

## 3. Plugin cũ đã gỡ (không dùng nữa)

Các plugin sau đã được gỡ khỏi `opencode.json` và dọn khỏi `~/.cache/opencode/npm/`:

- `@involvex/oh-my-gui` (`0.13.0`, Oh My Rune `0.0.3`)
- `projects-sidebar` (`0.1.0`, local path cũ)
- `opencode-desktop-projects-sidebar` (entry bị tắt `-`)
- `@chenlongapps/opencode-token-usage` (entry bị tắt `-`)
- Cache mồ côi đã xóa: `opencode-auto-title-fallback@latest`, `opencode-cost-guard@latest`, `@magpie-community`

---

## 4. Cài lại trên máy mới

1. Copy plugin local vào `~/.config/opencode/plugins/loop-guard/index.ts`.
2. Cài 3 plugin npm bằng CLI của OpenCode (hoặc dán mảng `plugins` ở mục 2 vào `~/.config/opencode/opencode.json`):
   ```bash
   opencode plugin add opencode-skills-collection
   opencode plugin add opencode-plugin-ssh
   opencode plugin add @plannotator/opencode
   ```
3. Chạy `opencode reload` và kiểm tra lại bằng:
   ```bash
   opencode plugin list --builtin
   ```
   (hoặc khởi động lại ứng dụng OpenCode Desktop nếu giao diện còn giữ cache cũ).
