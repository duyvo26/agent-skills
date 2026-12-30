# ZCode Configuration Snapshot

Bộ cấu hình tái lập môi trường **ZCode** (global prompt, 13 custom agent, hook local `loop-guard`, script OCR fallback).

> **Bảo mật:** Folder này **không** chứa `~/.zcode/v2/provider_config.json` (provider `apiKey`), `~/.zcode/cli/config.json` (MCP headers), `.env`, `.ssh-vault/`, API key, token hay IP nội bộ. Khi cài trên máy mới, tự cấu hình provider/MCP theo [MCP.md](../../MCP.md).

## Thành phần

- [AGENTS.md](AGENTS.md) — Global prompt (delegate-first, Communication, Model & Fallback, Permissions/Secrets/Destructive ops, 3-tier Code Intelligence Gate, OCR/Vision, `_tmp/`, no unrequested test runs, SSH Vault).
- `agents/` — 13 custom agent definitions (frontmatter ZCode: `model: 9router/DEVELOP`, `thoughtLevel`, `tools` allowlist, `injectAgentsMd: false`):
  - `bug-hunter`, `code-explorer`, `code-reviewer`, `code-writer`, `commit-writer`, `content-writer`, `doc-writer`, `frontend-writer`, `office-worker`, `server-ops`, `test-writer`, `vision-worker`, `web-researcher`
- `hooks/loop-guard.py` — Hook (PreToolUse `check` + PostToolUseFailure `record`, matcher `Bash`) chặn lặp lệnh Bash lỗi lần thứ 3 trong 1 giờ (`LOOP GUARD`).
- `tools/ocr-extract.py` — Script CLI fallback gọi Apple Vision OCR MCP local (dùng bởi `AGENTS.md` và `vision-worker`).

## Khôi phục vào `~/.zcode/`

Backup `~/.zcode/` cũ trước khi ghi đè:

```bash
mkdir -p ~/.zcode/agents ~/.zcode/hooks ~/.zcode/agents/tools
cp harness/zcode/AGENTS.md ~/.zcode/AGENTS.md
cp harness/zcode/agents/*.md ~/.zcode/agents/
cp harness/zcode/hooks/loop-guard.py ~/.zcode/hooks/loop-guard.py
cp harness/zcode/tools/ocr-extract.py ~/.zcode/agents/tools/ocr-extract.py
chmod +x ~/.zcode/hooks/loop-guard.py ~/.zcode/agents/tools/ocr-extract.py
```

Sau đó:
1. Cấu hình provider `9router` và MCP trong `~/.zcode/v2/provider_config.json` + `~/.zcode/cli/config.json` (tham khảo [MCP.md](../../MCP.md)).
2. Wire hook `loop-guard.py` trong `~/.zcode/cli/config.json`: `PreToolUse` (matcher `Bash`) → `python3 ~/.zcode/hooks/loop-guard.py check`; `PostToolUseFailure` (matcher `Bash`) → `python3 ~/.zcode/hooks/loop-guard.py record`.
3. Vision: OCR văn bản bằng Apple Vision local (`ocr` MCP / `ocr-extract.py`); phân tích pixel dùng model vision của 9router (`9router/DEVELOP` hỗ trợ image input, bật `supportsImage: true` trong `provider_config.json` cho model vision). Không cần script local `vision-ask.py`.
4. Cài đặt skills từ repo gốc (`../../install_all_skills.sh`).
5. Khởi động lại ZCode; `~/.zcode/AGENTS.md` chỉ được nạp ở **session kế tiếp**, còn `agents/*.md` được đọc lại mỗi lần spawn subagent.

Xem thêm cấu hình OpenCode tương ứng tại [../opencode/README.md](../opencode/README.md).
