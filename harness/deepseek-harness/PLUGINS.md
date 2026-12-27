# DeepSeek Harness (DSH) Plugins Inventory & Reinstall Guide

Danh sách các plugin đang dùng trong DeepSeek Harness Desktop (`~/.dsh/profiles/desktop/`), kèm nguồn cài, phiên bản tham chiếu, các tuỳ chỉnh cấu hình quan trọng và bản vá local.

> **Bảo mật:** Không lưu API key, token, mật khẩu hay nội dung `~/.dsh/.credentials.yaml` trong file này. Danh sách MCP server đi kèm xem tại [MCP.md](../../MCP.md).

---

## 1. Bảng tổng hợp plugin bên thứ 3

| Plugin | Chức năng chính | Phiên bản tham chiếu | Nguồn cài (`dependencies`) | Ghi chú / cấu hình local |
|---|---|---|---|---|
| `dsh-composer-plus` | Tiện ích mở rộng cho DSH: thêm ngôn ngữ UI (`vi`…), panel Changes, tìm kiếm trong nội dung chat, turn rollback, xoá chat vào Trash, `/plan` (`Shift+Tab`), kéo-thả queue, tự khôi phục chat đang chạy sau restart, deeplinks, Auto Review allow-for-chat, Branch per chat (git worktree), v.v. | `1.55.0` | `github:furkancak1r/dsh-composer-plus#3d77dbc2ac50a4e2bc739a41cc0d496b811a1c1e` | Đang **tắt** `worktreeChats` (*Branch riêng cho từng cuộc trò chuyện*) trong `~/.dsh/storages/dsh-composer-plus/worktrees.json` |
| `dsh-project-shader` | Tô màu theo project & session ở thanh bên DSH (gradient wash, vạch `\|`, màu folder, neon glow cho light/dark, trạng thái running/pending/unread, ghim nhiều project, preset & export/import JSON) | `1.8.0` | `github:omnifj/dsh-project-shader` | **Đã patch local** fallback ngôn ngữ sang tiếng Anh trong `client.js` (xem mục 3.2) |
| `@michengai/dsh-skills-manager` | Nạp và quản lý tập trung các Agent Skills local trong DeepSeek Harness | `1.5.26` | npm `^1.5.26` ([repo](https://github.com/MichengAI/dsh-skills-manager)) | — |
| `@nanmicoder/dsh-agent-teams` | Điều phối nhóm nhiều agent (captain, members, task DAG có dependency, messaging, cây theo dõi trong GUI) | `0.1.34` | npm `0.1.34` ([repo](https://github.com/NanmiCoder/dsh-agent-teams)) | Lưu trạng thái team ở `<workspace>/.agent-teams/` |
| `dsh-chat-import` | Nhập lịch sử chat từ 25+ AI coding agent (như OpenCode) vào DSH để tiếp tục hội thoại, giữ nguyên tool call / reasoning / kết quả, hỗ trợ export ngược | `0.27.0` | `github:Nwflower/dsh-chat-import` | Lưu cache/ignores ở `~/.dsh/dsh-chat-import/` |
| `dsh-mcp-manager-plus` | Trang cài đặt quản lý MCP server trên trình duyệt (liệt kê, bật/tắt, cấu hình, thêm MCP server), ghi bền vào `cordis.patch.yml` | `0.5.3` | `github:appthin/dsh-mcp-manager-plus` | — |
| `dsh-model-compat-guard` | Guard tương thích cho model bên thứ 3: sửa giới hạn compaction, fail-safe sandbox escalation, bổ sung mô tả tool bị thiếu | `0.4.0` | `github:782042369/dsh-model-compat-guard` | — |

---

## 2. Bundle tích hợp sẵn (`dsh.profile.bundles`)

Ngoài 7 plugin bên thứ 3 trên, profile desktop hiện nạp kèm 6 bundle gốc của DSH:

- `@deepseek-ai/dsh-base`
- `@deepseek-ai/dsh-web-app`
- `@deepseek-ai/dsh-desktop-host`
- `@deepseek-ai/dsh-experimental-forge-bundle`
- `@deepseek-ai/dsh-experimental-plugin-market-bundle`
- `@deepseek-ai/dsh-experimental-auto-review`

---

## 3. Lưu ý cấu hình & bản vá local

### 3.1 `dsh-composer-plus` — tắt tự tạo git worktree mỗi lần chat mới
- Mặc định plugin bật **`worktreeChats`** (*Branch riêng cho từng cuộc trò chuyện* / *Branch per chat*): ở màn hình *New chat*, chip nhánh tự chọn `Branch mới`, khiến tin nhắn đầu tiên tự chạy `git worktree add` dưới `.worktrees/`, tạo workspace và session mới.
- Để chat trực tiếp trên thư mục repo chính, tắt tại **Cài đặt → Composer Plus → Branch riêng cho từng cuộc trò chuyện** (tạo file `~/.dsh/storages/dsh-composer-plus/worktrees.json`):
  ```json
  { "on": false }
  ```
- Nếu đã lỡ sinh worktree rác và xoá tay thư mục, chạy `git worktree prune` để dọn metadata `prunable` trong `.git/worktrees/`, `git worktree remove <path>` cho worktree còn trên đĩa, và `git branch -d <branch>` để xoá nhánh phụ không dùng.

### 3.2 `dsh-project-shader` — ép fallback về tiếng Anh khi DSH dùng `vi`
- Plugin chỉ có 2 bộ ngôn ngữ `en` và `zh` (khớp key hoàn toàn), nhưng bản gốc fallback mọi ngôn ngữ khác `en` (kể cả `vi`) về **`zh` (tiếng Trung)**.
- Bản vá tại `~/.dsh/profiles/desktop/node_modules/dsh-project-shader/client.js` (dòng ~1511–1518):
  ```js
  // Plugin copy is bilingual; English is the default for every locale
  // that is not explicitly Chinese (matching the host fallback chain).
  const flat = { zh: flattenDict(dictionaries.zh, '', {}), en: flattenDict(dictionaries.en, '', {}) };
  const t = (key, params) => {
    const snapshot = typeof ctx.locale.getSnapshot === 'function' ? ctx.locale.getSnapshot() : undefined;
    const active = String(snapshot?.active ?? 'en').toLowerCase();
    const lang = active.startsWith('zh') ? 'zh' : 'en';
    const template = flat[lang][key] ?? flat.en[key] ?? flat.zh[key] ?? key;
  ```
- Sau khi sửa cần **khởi động lại DeepSeek Harness Desktop**.
- **Lưu ý khi nâng cấp plugin:** cập nhật hoặc cài lại `dsh-project-shader` sẽ ghi đè `client.js`, cần áp lại patch trên (trừ khi upstream đã đổi fallback).

### 3.3 Tuỳ chỉnh mặc định trong `~/.dsh/profiles/desktop/cordis.patch.yml`
Các key chính đang đặt (không kèm thông tin xác thực hay URL/IP nội bộ):

```yaml
- id: agent-team
  name: '@deepseek-ai/dsh-agent-team'
  config:
    maxTasks: 256
    defaultEnabled: true
- id: permission
  name: "@deepseek-ai/dsh-permission-presets"
  config:
    defaultPreset: read-only
- id: session-log-deepseek
  name: "@deepseek-ai/dsh-session-log-deepseek"
  config:
    enabled: false
- id: agent-preset-registry
  name: "@deepseek-ai/dsh-agent-preset-registry"
  config:
    default: standard
    selectedDefault: standard
- id: locale
  name: "@deepseek-ai/dsh-client-locale"
  config:
    preference: vi
```

> Lưu ý: kiểm tra `selectedDefault: standard` trong `agent-preset-registry` để phiên mới mở ở **Chế độ Tiêu chuẩn** thay vì vô tình bị chuyển sang `ptc`.

---

## 4. Snippet tham chiếu `~/.dsh/profiles/desktop/package.json`

```json
{
  "name": "dsh-profile-desktop",
  "private": true,
  "dependencies": {
    "@michengai/dsh-skills-manager": "^1.5.26",
    "@nanmicoder/dsh-agent-teams": "0.1.34",
    "dsh-chat-import": "github:Nwflower/dsh-chat-import",
    "dsh-composer-plus": "github:furkancak1r/dsh-composer-plus#3d77dbc2ac50a4e2bc739a41cc0d496b811a1c1e",
    "dsh-mcp-manager-plus": "github:appthin/dsh-mcp-manager-plus",
    "dsh-model-compat-guard": "github:782042369/dsh-model-compat-guard",
    "dsh-project-shader": "github:omnifj/dsh-project-shader"
  },
  "dsh": {
    "profile": {
      "bundles": [
        "@deepseek-ai/dsh-base",
        "@deepseek-ai/dsh-web-app",
        "@deepseek-ai/dsh-desktop-host",
        "@deepseek-ai/dsh-experimental-forge-bundle",
        "@deepseek-ai/dsh-experimental-plugin-market-bundle",
        "@deepseek-ai/dsh-experimental-auto-review",
        "dsh-mcp-manager-plus",
        "dsh-chat-import",
        "@nanmicoder/dsh-agent-teams",
        "dsh-composer-plus",
        "dsh-model-compat-guard",
        "@michengai/dsh-skills-manager",
        "dsh-project-shader"
      ]
    }
  }
}
```

---

## 5. Cài lại trên máy mới

1. Cài DeepSeek Harness Desktop và mở app một lần để tạo `~/.dsh/profiles/desktop/`.
2. Cài lại 7 plugin ở mục 1 qua Plugin Manager trong DSH (hoặc đồng bộ `dependencies` + `dsh.profile.bundles` trong `~/.dsh/profiles/desktop/package.json` rồi chạy cài đặt trong profile).
3. Tải global prompt `~/.dsh/AGENTS.md` (xem [README.md](../../README.md)) và cấu hình MCP server theo [MCP.md](../../MCP.md).
4. Tắt `worktreeChats` trong `dsh-composer-plus` (mục 3.1), kiểm tra `selectedDefault: standard` (mục 3.3).
5. Áp patch fallback tiếng Anh cho `dsh-project-shader/client.js` nếu DSH đặt ngôn ngữ `vi` (mục 3.2).
6. Khởi động lại DeepSeek Harness Desktop.
