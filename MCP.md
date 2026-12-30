# MCP Servers Inventory & Reinstall Guide

Danh sách các MCP server đang dùng / đã cấu hình (OpenCode, ZCode, DeepSeek Harness / DSH, Gemini/Antigravity) kèm chức năng, cách cài lại và snippet cấu hình không chứa secret.

> **Bảo mật:** Không lưu API key, Bearer token, mật khẩu hay private key trong file này. Luôn thay các placeholder `<YOUR_...>` bằng credential store / biến môi trường local của máy bạn.

---

## 1. Bảng tổng hợp

| MCP Server | Chức năng chính | DSH | OpenCode | ZCode | Gemini | Transport | Nguồn cài / phiên bản tham chiếu |
|---|---|---|---|---|---|---|---|
| `spannercg` | Code knowledge graph, truy vết luồng gọi, phân tích kiến trúc & phạm vi ảnh hưởng (khi repo có `.spannercg/`) | On | On* | On | On | `stdio` | npm `@google-cloud/spannercg` (`0.1.19`) |
| `serena` | LSP code intelligence: đọc sâu symbol, tìm references, sửa code chính xác | On | On | On (local) | — | HTTP (`127.0.0.1:19121/mcp`) | `uv tool` `serena-agent` (`2.1.1.dev0`, remote qua SSH tunnel hoặc local stdio) |
| `context7` | Tra cứu tài liệu thư viện / framework mới nhất | On | On | On | — | `stdio` | npm `@upstash/context7-mcp` (`4.9.1`) |
| `ocr` | OCR trích xuất chữ từ ảnh 100% offline trên macOS (Apple Vision) | On | On | On | — | `stdio` | Binary local `vision-mcp-server` (cần backup thủ công) |
| `nodebase` | Kho tri thức hạ tầng SSH local (servers, nodes, services, runbooks, audit; không lưu secret) | On | On | On | — | `stdio` | `NodeBase.app` (`0.1.0`) + DB local |
| `21st` | Tìm & sinh component / UI Magic từ 21st.dev | On | On | On | — | HTTP | Remote `https://21st.dev/api/mcp` + `x-api-key` |
| `openproject` | Quản lý project / work package / workflow trên OpenProject 18+ self-hosted | Off | On | Off | — | HTTP | Remote `<OPENPROJECT_URL>/mcp` + Bearer token |
| `rea` | Reverse engineering CLI & MCP server | — | Off | Off | — | `stdio` | npm `rea-agents` (`6.9.0`) |
| `solidcraft` | MCP server tích hợp của ứng dụng `SolidCraft.app` | — | Off | Off | — | `stdio` | `SolidCraft.app` (`0.52.0`) |

*\*Lưu ý ở ZCode:* MCP cấu hình trong `~/.zcode/cli/config.json` (`serena_local` bật, `serena` remote tắt; OCR binary `~/.zcode/mcp/vision-mcp-server/vision-mcp-server`, script fallback `~/.zcode/agents/tools/ocr-extract.py`).

*\*Lưu ý ở OpenCode:* `spannercg` hiện nằm ở `mcp.spannercg` (ngoài `mcp.servers`) trong `~/.config/opencode/opencode.json`.

---

## 2. Chi tiết & cách cài từng MCP

### 2.1 `spannercg` — Code graph & call-chain tracing
- **Khi nào dùng:** Phân tích kiến trúc, truy vết call graph (kể cả dynamic dispatch), tìm module liên quan và phạm vi ảnh hưởng trước khi sửa code (tầng 1 trong `AGENTS.md`). Chỉ kích hoạt khi repo có thư mục `.spannercg/`.
- **Cài đặt:**
  ```bash
  npm install -g @google-cloud/spannercg
  ```
- **Kiểm tra:** `spannercg --version` (tham chiếu: `0.1.19`).
- **Lệnh chạy MCP:** `spannercg serve --mcp` (`stdio`).

### 2.2 `serena` — LSP symbol navigation & precise edits
- **Khi nào dùng:** Đọc sâu symbol, tìm references, chỉnh sửa code chính xác qua `initial_instructions`, `activate_project`, `serena_repl` (tầng 2 trong `AGENTS.md`).
- **Chế độ remote (đang dùng mặc định trên DSH & OpenCode):**
  - Endpoint: `http://127.0.0.1:19121/mcp` (Streamable HTTP, `oauth: false`).
  - Forward qua SSH tunnel bằng LaunchAgent `~/Library/LaunchAgents/com.spannercg.serena-tunnel.plist`:
    ```bash
    /usr/bin/ssh -N -o ExitOnForwardFailure=yes -o ServerAliveInterval=30 -o ServerAliveCountMax=3 \
      -L 127.0.0.1:19121:127.0.0.1:9121 spannercg-server
    ```
  - Lưu ý: cần khai báo SSH alias `spannercg-server` trong `~/.ssh/config` trên máy mới.
- **Chế độ local fallback (`serena_local` — đang `disabled` trên OpenCode):**
  ```bash
  uv tool install git+https://github.com/oraios/serena
  ```
  - Kiểm tra: `~/.local/bin/serena --version` (tham chiếu: `2.1.1.dev0`).
  - Lệnh chạy MCP: `~/.local/bin/serena start-mcp-server --context zcode` (`stdio`).

### 2.3 `context7` — Library docs lookup
- **Khi nào dùng:** Tra cứu API/documentation mới nhất của thư viện và framework trước khi viết code.
- **Cài đặt:**
  ```bash
  npm install -g @upstash/context7-mcp
  ```
- **Kiểm tra:** đường dẫn trên macOS Homebrew Node thường là `/opt/homebrew/bin/context7-mcp` (phiên bản tham chiếu: `4.9.1`).
- **Lệnh chạy MCP:** `node /opt/homebrew/bin/context7-mcp` (`stdio`). *(Nếu cài qua nvm thì đổi đường dẫn sang bin tương ứng.)*

### 2.4 `ocr` — Local Apple Vision OCR (macOS)
- **Khi nào dùng:** Trích xuất chữ (OCR) từ ảnh, screenshot, tài liệu **hoàn toàn offline** trên macOS (không upload ảnh).
- **Tool:** `ocr_extract_text` với tham số khuyến nghị:
  ```json
  { "languages": ["vi-VN", "en-US"], "recognitionLevel": "accurate", "usesLanguageCorrection": false }
  ```
- **Vị trí hiện tại:**
  - Binary MCP: `~/.config/opencode/mcp/vision-mcp-server/vision-mcp-server`
  - Script CLI fallback: `~/.config/opencode/scripts/ocr-extract.py` (`python3 ~/.config/opencode/scripts/ocr-extract.py --check`)
- **Lưu ý cài lại:** Đây là **binary macOS local** (không cài từ npm/uv) — hãy sao lưu thư mục `~/.config/opencode/mcp/vision-mcp-server/` và `ocr-extract.py` khi chuyển máy.

### 2.5 `nodebase` — SSH infrastructure knowledge base
- **Khi nào dùng:** Tìm server/node/LXC/VM/service, đọc metadata kết nối và runbook, ghi lại thay đổi hạ tầng (không lưu private key/password qua MCP). Xem thêm [skill_nodebase_mcp/SKILL.md](skill_nodebase_mcp/SKILL.md).
- **Cài đặt:** Cài `/Applications/NodeBase.app` (tham chiếu: `0.1.0`).
- **Tự chạy nền (macOS LaunchAgent):** `~/Library/LaunchAgents/com.duyvo26.nodebase.plist` (`RunAtLoad` + `KeepAlive`, `LimitLoadToSessionType: Aqua`) chạy `/Applications/NodeBase.app/Contents/MacOS/nodebase`.
- **Lệnh chạy MCP:**
  - Command: `/Applications/NodeBase.app/Contents/MacOS/nodebase-bin mcp --actor <tool-name>` (ví dụ `opencode` hoặc `dsh`)
  - Env: `NODEBASE_DB="$HOME/Library/Application Support/NodeBase/nodebase.db"`
  - Trên OpenCode đang dùng `"protocol": "legacy"`.

### 2.6 `21st` — 21st.dev UI / component MCP
- **Khi nào dùng:** Tìm kiếm, tham khảo và tạo UI component hiện đại.
- **Transport:** Streamable HTTP (`https://21st.dev/api/mcp`).
- **Xác thực:** Header `x-api-key: <YOUR_21ST_API_KEY>`.

### 2.7 `openproject` — OpenProject 18+ self-hosted MCP
- **Khi nào dùng:** Tạo/cập nhật work package, trạng thái, workflow, milestone, tiến độ dự án trên OpenProject 18+. Xem chi tiết cấu hình và endpoint tại [skill_openproject_project_setup/SKILL.md](skill_openproject_project_setup/SKILL.md).
- **Transport:** Streamable HTTP (`<OPENPROJECT_URL>/mcp`).
- **Xác thực:** Header `Authorization: Bearer <YOUR_OPENPROJECT_TOKEN>`.
- **Trạng thái hiện tại:** Bật trên OpenCode, tắt (`disabled: true`) trên DSH.

### 2.8 Optional / Disabled: `rea`
- **Chức năng:** Reverse engineering CLI & MCP server (`rea-agents`, tham chiếu `6.9.0`).
- **Cài đặt:** `npm install -g rea-agents`
- **Lệnh chạy MCP:** `node <path-to-rea> mcp` (`stdio`).

### 2.9 Optional / Disabled: `solidcraft`
- **Chức năng:** MCP server đi kèm ứng dụng `SolidCraft.app` (tham chiếu `0.52.0`).
- **Lệnh chạy MCP:** `/Applications/SolidCraft.app/Contents/MacOS/solidcraft-cli mcp` (`stdio`).

---

## 3. Snippet cấu hình mẫu (không chứa secret)

### 3.1 OpenCode (`~/.config/opencode/opencode.json`)
```json
{
  "mcp": {
    "timeout": { "startup": 60000, "catalog": 60000 },
    "servers": {
      "spannercg": {
        "type": "local",
        "command": ["spannercg", "serve", "--mcp"]
      },
      "serena": {
        "type": "remote",
        "url": "http://127.0.0.1:19121/mcp",
        "oauth": false
      },
      "serena_local": {
        "type": "local",
        "command": ["<HOME>/.local/bin/serena", "start-mcp-server", "--context", "zcode"],
        "protocol": "2026-07-28",
        "disabled": true
      },
      "context7": {
        "type": "local",
        "command": ["/opt/homebrew/bin/node", "/opt/homebrew/bin/context7-mcp"]
      },
      "ocr": {
        "type": "local",
        "command": ["<HOME>/.config/opencode/mcp/vision-mcp-server/vision-mcp-server"]
      },
      "nodebase": {
        "type": "local",
        "command": ["/Applications/NodeBase.app/Contents/MacOS/nodebase-bin", "mcp", "--actor", "opencode"],
        "environment": {
          "NODEBASE_DB": "<HOME>/Library/Application Support/NodeBase/nodebase.db"
        },
        "protocol": "legacy"
      },
      "21st": {
        "type": "remote",
        "url": "https://21st.dev/api/mcp",
        "oauth": false,
        "headers": { "x-api-key": "<YOUR_21ST_API_KEY>" }
      },
      "openproject": {
        "type": "remote",
        "url": "<OPENPROJECT_URL>/mcp",
        "oauth": false,
        "headers": { "Authorization": "Bearer <YOUR_OPENPROJECT_TOKEN>" }
      },
      "rea": {
        "type": "local",
        "command": ["node", "<PATH_TO_REA>", "mcp"],
        "disabled": true
      },
      "solidcraft": {
        "type": "local",
        "command": ["/Applications/SolidCraft.app/Contents/MacOS/solidcraft-cli", "mcp"],
        "disabled": true
      }
    }
  }
}
```

### 3.2 DeepSeek Harness / DSH (`~/.dsh/profiles/desktop/cordis.patch.yml`)
```yaml
- insert:
    - id: mcp-server-serena
      name: '@deepseek-ai/dsh-mcp-client'
      config:
        serverName: serena
        transport: streamable-http
        url: http://127.0.0.1:19121/mcp
        startupTimeoutMs: 60000
    - id: mcp-server-context7
      name: '@deepseek-ai/dsh-mcp-client'
      config:
        serverName: context7
        transport: stdio
        command: /opt/homebrew/bin/node
        args:
          - /opt/homebrew/bin/context7-mcp
        startupTimeoutMs: 60000
    - id: mcp-server-ocr
      name: '@deepseek-ai/dsh-mcp-client'
      config:
        serverName: ocr
        transport: stdio
        command: <HOME>/.config/opencode/mcp/vision-mcp-server/vision-mcp-server
        startupTimeoutMs: 60000
    - id: mcp-server-nodebase
      name: '@deepseek-ai/dsh-mcp-client'
      config:
        serverName: nodebase
        transport: stdio
        command: /Applications/NodeBase.app/Contents/MacOS/nodebase-bin
        args:
          - mcp
          - --actor
          - dsh
        env:
          NODEBASE_DB: <HOME>/Library/Application Support/NodeBase/nodebase.db
        startupTimeoutMs: 60000
    - id: mcp-server-21st
      name: '@deepseek-ai/dsh-mcp-client'
      config:
        serverName: 21st
        transport: streamable-http
        url: https://21st.dev/api/mcp
        headers:
          x-api-key: <YOUR_21ST_API_KEY_TEMPLATE>
        startupTimeoutMs: 60000
        expandTemplates: true
      inject:
        - credentials
    - id: mcp-server-openproject
      name: '@deepseek-ai/dsh-mcp-client'
      config:
        serverName: openproject
        transport: streamable-http
        url: <OPENPROJECT_URL>/mcp
        headers:
          Authorization: Bearer <YOUR_OPENPROJECT_TOKEN_TEMPLATE>
        startupTimeoutMs: 60000
        expandTemplates: true
      inject:
        - credentials
    - id: mcp-server-spannercg
      name: '@deepseek-ai/dsh-mcp-client'
      config:
        serverName: spannercg
        transport: stdio
        command: node
        args:
          - <GLOBAL_NODE_MODULES>/@google-cloud/spannercg/dist/bin/codegraph.js
          - serve
          - --mcp
        startupTimeoutMs: 60000
- id: mcp-server-openproject
  disabled: true
```

### 3.3 Gemini CLI / `mcpServers` (`~/.gemini/settings.json`)
```json
{
  "mcpServers": {
    "spannercg": {
      "command": "spannercg",
      "args": ["serve", "--mcp"]
    }
  }
}
```

---

## 4. Checklist cài lại trên máy mới

1. Cài package CLI:
   ```bash
   npm install -g @google-cloud/spannercg @upstash/context7-mcp
   # tuỳ chọn nếu dùng rea:
   npm install -g rea-agents
   # tuỳ chọn nếu chạy Serena local:
   uv tool install git+https://github.com/oraios/serena
   ```
2. Khôi phục **binary/app macOS local**:
   - Copy lại `~/.config/opencode/mcp/vision-mcp-server/` và `~/.config/opencode/scripts/ocr-extract.py`.
   - Cài `/Applications/NodeBase.app` (và khôi phục `~/Library/Application Support/NodeBase/nodebase.db` nếu muốn giữ inventory cũ).
   - *(Tuỳ chọn)* Cài `/Applications/SolidCraft.app` nếu cần `solidcraft`.
3. Khôi phục LaunchAgents (nếu dùng):
   - `com.spannercg.serena-tunnel.plist` (kèm SSH alias `spannercg-server` trong `~/.ssh/config`) → `launchctl load ~/Library/LaunchAgents/com.spannercg.serena-tunnel.plist`
   - `com.duyvo26.nodebase.plist` → `launchctl load ~/Library/LaunchAgents/com.duyvo26.nodebase.plist`
4. Điền API key/token cho `21st` và `openproject` vào secret store / config local của từng tool (DSH: `~/.dsh/.credentials.yaml` qua UI; OpenCode: `opencode.json` không commit git).
5. Kiểm tra nhanh sau khi cài:
   - `python3 ~/.config/opencode/scripts/ocr-extract.py --check`
   - `spannercg --version`
   - `~/.local/bin/serena --version` (nếu cài local)
   - Khởi động lại DSH / mở session OpenCode mới để nạp lại danh sách MCP.