# OpenCode Configuration Snapshot

Bộ cấu hình tái lập môi trường **OpenCode** (global prompt, 13 custom agent, plugin local `loop-guard`, script OCR local, theme CLI và danh sách plugin đang dùng).

> **Bảo mật:** Folder này **không** chứa `opencode.json`, `service.json`, `secrets/`, `auth.json`, API key, token hay IP nội bộ. Khi cài trên máy mới, tự cấu hình provider/MCP theo [MCP.md](../../MCP.md).

## Thành phần

- [AGENTS.md](AGENTS.md) — Global prompt (delegate-first, Communication, Model auto/per-request, Permissions/Secrets/Destructive ops, 3-tier Code Intelligence Gate, OCR/Vision, `_tmp/`, no unrequested test runs, SSH Vault).
- [PLUGINS.md](PLUGINS.md) — Danh sách 4 plugin đang dùng, snippet `opencode.json` (chỉ mảng `plugins`) và hướng dẫn cài lại.
- `agents/` — 13 custom agent definitions (frontmatter V2 `permissions`; model tự chọn theo default của OpenCode, chỉ set khi người dùng yêu cầu):
  - `bug-hunter`, `code-explorer`, `code-reviewer`, `code-writer`, `commit-writer`, `content-writer`, `doc-writer`, `frontend-writer`, `office-worker`, `server-ops`, `test-writer`, `vision-worker`, `web-researcher`
- `plugins/loop-guard/index.ts` — Plugin local chặn lặp lệnh shell lỗi lần thứ 3 trong 1 giờ.
- `scripts/ocr-extract.py` — Script CLI fallback gọi Apple Vision OCR MCP local (dùng bởi `AGENTS.md` và `vision-worker`).
- `cli.json` & `themes/kurumi-moonlit.json` — Theme CLI đang dùng (`kurumi-moonlit`, chế độ `dark`).

## Khôi phục vào `~/.config/opencode/`

Backup `~/.config/opencode/` cũ trước khi ghi đè:

```bash
mkdir -p ~/.config/opencode/agents ~/.config/opencode/plugins/loop-guard ~/.config/opencode/scripts ~/.config/opencode/themes
cp harness/opencode/AGENTS.md ~/.config/opencode/AGENTS.md
cp harness/opencode/agents/*.md ~/.config/opencode/agents/
cp harness/opencode/plugins/loop-guard/index.ts ~/.config/opencode/plugins/loop-guard/index.ts
cp harness/opencode/scripts/ocr-extract.py ~/.config/opencode/scripts/ocr-extract.py
chmod +x ~/.config/opencode/scripts/ocr-extract.py
cp harness/opencode/cli.json ~/.config/opencode/cli.json
cp harness/opencode/themes/kurumi-moonlit.json ~/.config/opencode/themes/kurumi-moonlit.json
```

Sau đó:
1. Cài 3 plugin npm theo hướng dẫn trong [PLUGINS.md](PLUGINS.md).
2. Cấu hình `provider` và `mcp` trong `~/.config/opencode/opencode.json` (tham khảo [MCP.md](../../MCP.md)).
3. Cài đặt skills từ repo gốc (`../../install_all_skills.sh`).
4. Mở phiên mới (để nạp `AGENTS.md`) hoặc chạy `opencode reload` (các file `agents/*.md`, `skills/`, `opencode.json` được nạp live).
