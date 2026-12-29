---
name: nodebase-mcp
description: "Kho tri thức hạ tầng SSH local qua MCP server nodebase (servers, nodes, services, notes, audit). Dùng khi cần tìm server/node/service để SSH/deploy, đọc thông tin kết nối/runbook, ghi chú vận hành, nạp thông tin SSH mới phát hiện hoặc báo cáo thay đổi hạ tầng. Keywords: nodebase, ssh server, node, lxc, vm, service, infrastructure, inventory, deploy, runbook, report change, MCP tools ssh_search, ssh_get_server."
---

# Skill: nodebase-mcp — Làm việc với kho tri thức hạ tầng NodeBase qua MCP

## Khi nào dùng

- Người dùng nhắc tới server, node (CT/VM/LXC), service, IP, SSH, deploy hoặc môi trường hạ tầng mà agent chưa biết đường vào.
- Cần đọc runbook/ghi chú vận hành trước khi sửa hệ thống.
- Vừa phát hiện server/node/service mới (qua SSH, Proxmox, aaPanel, Docker...) cần lưu vào kho tri thức.
- Vừa thực hiện thay đổi thực tế trên server (cài Docker, thêm Nginx, đổi port...) cần ghi lại cho agent sau.
- Người dùng nói "kiểm tra server", "deploy API", "tìm node chạy app X", "ghi chú lại server này".

## Nguyên tắc bắt buộc

1. **Tìm trước, SSH sau:** trước khi SSH/deploy/sửa server, luôn gọi `ssh_search` (hoặc `ssh_list_servers`) để tra NodeBase.
2. **Secret qua tool riêng:** NodeBase local-first nên agent ĐƯỢC lưu và đọc secret. Lưu password/private key bằng `ssh_set_credential` (mã hoá AES-256-GCM); đọc lại bằng `ssh_get_credential` (admin, audit `credential.read`). KHÔNG lưu secret vào note/summary/details hay in ra output; dùng để kết nối rồi bỏ.
3. **Thiếu thì nạp:** nếu server/node/service chưa có trong KB, sau khi xác minh thông tin, nạp bằng tool ghi (`ssh_create_server`, `ssh_create_node`, `ssh_add_service`, `ssh_add_note`). Không bịa dữ liệu chưa xác minh.
4. **Xác minh thực tế:** KB chỉ là nguồn ban đầu; trạng thái thật (service còn chạy?, port còn mở?, IP còn đúng?) phải kiểm tra trên server nếu có quyền.
5. **Ghi lại thay đổi:** sau khi hoàn tất thay đổi thực tế, gọi `ssh_report_change` (change note + audit `agent.change`); ghi runbook/cảnh báo bằng `ssh_add_note`.
6. **Chạy local không cần token:** MCP NodeBase local mặc định actor `mcp-local` (read + write). Chỉ dùng `--token`/`--read-only` khi được yêu cầu hoặc khi NodeBase expose qua mạng.

## Fallback khi MCP chưa được cấu hình

- Nếu agent chưa có tool `ssh_search`/`ssh_list_servers`: **không bị chặn** — làm theo quy trình cũ:
  - Đọc `.ssh-vault/` của dự án bằng skill `ssh-server-inventory` (`scripts/ssh_vault.py list/get`), hoặc
  - Gọi REST local `http://127.0.0.1:8787` (loopback không cần token) / CLI `nodebase` để tra kho tri thức, hoặc dùng SSH/runbook sẵn có theo `skill: ssh-no-hang`.
- Sau khi phát hiện server/node/service mới: lưu vào `.ssh-vault/` (nếu dự án có vault) và hướng dẫn người dùng thêm MCP config (menu bar NodeBase → **Copy MCP config**, hoặc trang **Tài liệu MCP**); khi MCP đã kết nối thì nạp dữ liệu vào MCP bằng các tool ghi.
- Khi MCP đã sẵn sàng: ưu tiên MCP-first (không đọc `.ssh-vault/` thay thế cho MCP).

## Kiểm tra MCP đã kết nối chưa

- Nếu danh sách tool có `ssh_search` / `ssh_list_servers` → MCP `nodebase` đã sẵn sàng.
- Nếu chưa có: hướng dẫn người dùng thêm MCP config (lấy từ menu bar NodeBase → **Copy MCP config**, hoặc trang **Tài liệu MCP** tại `http://127.0.0.1:8787/#/mcp`):

```json
{
  "mcpServers": {
    "nodebase": {
      "command": "/Applications/NodeBase.app/Contents/MacOS/nodebase-bin",
      "args": ["mcp", "--actor", "opencode"],
      "env": { "NODEBASE_DB": "/Users/<user>/Library/Application Support/NodeBase/nodebase.db" }
    }
  }
}
```

- Sau khi kết nối lại MCP, dùng các tool bên dưới để nạp dữ liệu còn thiếu.

## Bộ tool (18 tool: 10 read, 8 write)

| Tool | Scope | Dùng khi |
|---|---|---|
| `ssh_search` | read | Tìm theo mục đích, tên app, IP, OS, tag, nội dung note. **Bắt đầu ở đây.** |
| `ssh_list_servers` | read | Liệt kê server, lọc `query/tag/status/role` |
| `ssh_get_server` | read | Chi tiết server + nodes/services + notes server-level |
| `ssh_list_nodes` | read | Nodes của một server kèm services |
| `ssh_get_node` | read | Chi tiết node + server cha + services + notes |
| `ssh_get_connection_profile` | read | Metadata SSH (host/port/user/auth/guidance, **không secret**) cho server hoặc node |
| `ssh_get_related_nodes` | read | Node cùng server / node dùng chung tên service |
| `ssh_get_server_documentation` | read | "Sổ tay vận hành": notes server + từng node/services/notes |
| `ssh_get_history` | read | Audit gần đây (lọc server/node/action/actor/limit) |
| `ssh_get_credential` | read (yêu cầu admin) | Đọc lại private key/password đã lưu của server (local-first, có audit `credential.read`) |
| `ssh_set_credential` | write | Lưu/thay private key/password cho server (mã hoá AES-256-GCM); **không** lưu secret vào note |
| `ssh_create_server` | write | Thêm server mới (name, host bắt buộc) |
| `ssh_update_server` | write | Sửa một phần thông tin server |
| `ssh_create_node` | write | Thêm node dưới server (`type`: lxc/vm/physical/container/database/build/other) |
| `ssh_update_node` | write | Sửa một phần node (đổi `server` cần truyền `server` để định danh) |
| `ssh_add_service` | write | Thêm/cập nhật service của node (upsert theo tên) |
| `ssh_add_note` | write | Ghi chú tri thức (category: general/deployment/runbook/warning/change) |
| `ssh_report_change` | write | Báo cáo thay đổi thực tế: tạo change note + audit `agent.change` |

## Quy trình chuẩn

1. **Tìm:** `ssh_search({ "query": "API vuonsamvodung" })` hoặc `ssh_list_servers({ "role": "hypervisor" })`.
2. **Đọc chi tiết:**
   - `ssh_get_server({ "server": "Proxmox cpanel" })`
   - `ssh_get_node({ "node": "CT102" })` (thêm `server` nếu tên node trùng giữa nhiều server)
   - `ssh_get_server_documentation({ "server": "Proxmox cpanel" })`
   - `ssh_get_connection_profile({ "node": "CT102" })`
3. **Xác minh live state** trên server (nếu được phép SSH) rồi mới kết luận hoặc sửa.
4. **Nạp/cập nhật KB:**
   - Server mới: `ssh_create_server({ "name": "...", "host": "...", "role": "...", "platform": "...", "tags": [...] })`
   - Node mới: `ssh_create_node({ "server": "...", "name": "CT102", "type": "lxc", "ip": "...", "os": "...", "purpose": "...", "ssh_access": "direct" })`
   - Service: `ssh_add_service({ "node": "CT102", "name": "Nginx", "kind": "web", "port": 80, "status": "running" })`
   - Ghi chú: `ssh_add_note({ "node": "CT102", "category": "deployment", "title": "...", "content": "..." })`
5. **Báo cáo thay đổi sau khi làm xong:**
   ```json
   ssh_report_change({
     "node": "CT306",
     "summary": "Đã cài Docker trên CT306; Docker daemon đang chạy.",
     "details": { "packages": ["docker.io"], "verified": true }
   })
   ```

## Xử lý lỗi tool (tool-level error JSON)

Kết quả lỗi có dạng `{"error": {"code": "...", "message": "..."}}` với `isError: true`:

- `validation_error` — thiếu/sai field (vd enum sai, port ngoài 1-65535). Đọc message, sửa args và gọi lại.
- `not_found` — ref không tồn tại. Dùng `ssh_search` để tìm ref đúng hoặc tạo mới nếu đã xác minh.
- `ambiguous` — tên node trùng nhiều server. Truyền thêm `"server": "<tên server>"`.
- `conflict` — trùng tên server/node. Dùng tool update/upsert thay vì create.
- `forbidden` — thiếu scope (vd token read-only). Không retry mù; báo người dùng hoặc nhờ cấu hình token/actor phù hợp.

## Không làm

- Không xoá server/node/service qua MCP (chỉ có create/update/upsert/note/report; việc xoá làm trên GUI/REST).
- Không lưu secret vào note/summary/details (dùng Credential vault qua REST/GUI). Nếu cần secret để SSH: đọc qua `ssh_get_credential`, dùng ngay, không copy vào output.
- Không coi KB là chân lý tuyệt đối: nếu mâu thuẫn với trạng thái thực tế, cập nhật lại KB và báo người dùng.
- Không gọi SSH bằng thông tin đoán mò; nếu guidance/profile nói `via_parent` thì phải đi qua server cha trước.
