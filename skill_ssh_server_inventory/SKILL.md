---
name: ssh-server-inventory
description: "Lưu & đọc thông tin SSH server theo dự án (vault mã hoá AES-256-GCM). Trigger: chuẩn hoá ssh server, chuẩn hoá ssh, lưu thông tin ssh, thêm server ssh, setup ssh server, deploy lên server, ssh vào server, thông tin server. Dùng khi cần lưu host/user/password/key và mục đích của server để các phiên chat sau tự deploy. Local-only, không commit/push/upload."
argument-hint: "[init|add|list|get|decrypt] [alias]"
metadata:
  author: duyvo26
  version: "1.0.1"
---

# Skill: SSH Server Inventory — Lưu thông tin SSH theo dự án (mã hoá)

## Mục tiêu

Mỗi dự án có một vault SSH riêng tại `<project>/.ssh-vault/` chứa danh sách server
(host, port, user, password/key, mục đích, dịch vụ, domain, ghi chú). Vault được
mã hoá AES-256-GCM bằng `vault.key` của chính dự án, chmod 600, và **không bao giờ**
được commit/push/upload. Nhờ đó phiên chat mới trong project có thể tự đọc và tự
deploy mà không cần bạn nhắc lại thông tin.

## Khi nào dùng

- Người dùng nói "chuẩn hoá ssh server", "lưu thông tin ssh", "thêm server ssh",
  "setup ssh server", "chuẩn hoá ssh".
- Người dùng đưa thông tin SSH/server mới.
- Người dùng kêu "deploy lên server", "ssh vào server", "triển khai project lên vps".
- Trước mọi thao tác SSH/deploy: kiểm tra `.ssh-vault/` của project trước.

### Ưu tiên NodeBase MCP (nếu có)

- Nếu agent đã kết nối MCP server `nodebase` (có tool `ssh_search`, `ssh_list_servers`) → dùng MCP-first theo `skill: nodebase-mcp` trước khi đọc `.ssh-vault/`; không đưa private key/password qua MCP.
- Nếu chưa có MCP → đọc/ghi `.ssh-vault/` theo skill này như cũ (fallback prompt), sau đó hướng dẫn người dùng bật MCP config (tray NodeBase → **Copy MCP config**) và nạp dữ liệu vào MCP khi kết nối được.

## Cấu trúc vault

```
<project>/.ssh-vault/
├── vault.key          # khoá riêng của dự án (32 byte, chmod 600, không lên git)
└── servers.md.enc     # toàn bộ Markdown danh sách server đã mã hoá AES-256-GCM
```

Nội dung sau khi giải mã (Markdown từng block):

```md
## <alias>
- Host: 172.16.10.24
- Port: 22
- User: root
- Auth: key .ssh-vault/<tên key> (project-local) | password: <mật khẩu>
- Mô tả (dùng để làm gì): ...
- Ứng dụng / dịch vụ: ...
- Domain / panel: ...
- Ghi chú: ...
- Cập nhật: 2026-12-17
```

## Key SSH (chỉ trong project)

- Private key phải đặt trong `.ssh-vault/` của project (vd. `.ssh-vault/id_ed25519`), chmod 600, đã gitignore.
- Không lưu key ở `~/.ssh` hay bất kỳ nơi nào khác; vault và key đều **local-only**, không commit/push/upload.
- Khi connect dùng key project-local: `ssh -i <project>/.ssh-vault/id_ed25519 user@host`.

## Công cụ

Script: `scripts/ssh_vault.py` (Python 3 + package `cryptography`).

```bash
# Khởi tạo vault cho project (tạo key + template + .gitignore)
python3 scripts/ssh_vault.py init --project <project_root>

# Giải mã ra stdout (để AI đọc)
python3 scripts/ssh_vault.py decrypt --project <project_root>

# Liệt kê alias + mục đích (che password)
python3 scripts/ssh_vault.py list --project <project_root>

# Lấy entry của 1 server
python3 scripts/ssh_vault.py get <alias> --project <project_root>

# Ghi/cập nhật: chuẩn bị Markdown đầy đủ rồi pipe vào encrypt
python3 scripts/ssh_vault.py encrypt --project <project_root> < servers.md
```

## Luồng "chuẩn hoá ssh server"

1. Xác định project root (git root hoặc thư mục hiện tại).
2. Chạy `init` → tạo `.ssh-vault/`, `vault.key`, template, cập nhật `.gitignore`.
3. Quét nguồn sẵn có (`.env`, docker-compose, README...) để điền sẵn; key SSH phải nằm trong `.ssh-vault/` của project.
   phần thiếu hỏi người dùng (mô tả server dùng để làm gì, host, user, key/password, dịch vụ, domain, ghi chú).
4. Giải mã template → merge entry theo alias/host (không trùng) → `encrypt`.
5. Tự thêm mục ngắn vào `AGENTS.md` của project (tạo nếu chưa có), **không chứa secret**:

```md
## SSH Server
- Thông tin server nằm trong `.ssh-vault/` (local-only, đã gitignore).
- Trước khi deploy/SSH: load skill `ssh-server-inventory` rồi đọc vault qua `scripts/ssh_vault.py`.
- Không commit/push/upload `.ssh-vault/`.
```

6. In báo cáo: file đã tạo, quyền, trạng thái git ignore, danh sách alias (che password).

## Luồng deploy/SSH (phiên chat mới)

1. Nếu project có `.ssh-vault/vault.key` → trước khi deploy/SSH chạy:
   `python3 scripts/ssh_vault.py list --project <root>` rồi `get <alias>`.
2. Dùng host/user/password (hoặc key) để thực hiện thao tác.
3. Ưu tiên key project-local trong `.ssh-vault/` (`ssh -i <project>/.ssh-vault/<key>`); password chỉ dùng khi không có key. Không tham chiếu `~/.ssh/config` hay key ngoài project.
4. Trong báo cáo cuối **không in đầy đủ password** (che bớt).

## Hard rules (bắt buộc)

- **Không bao giờ** ghi secret thật vào bất kỳ git repo, skill repo, project repo,
  commit, push hay upload nào. Vault chỉ nằm trong `.ssh-vault/` của project.
- Trước khi ghi: kiểm tra `.ssh-vault/` đã được gitignore và không bị track
  (`git check-ignore`, `git ls-files --error-unmatch`). Nếu chưa an toàn → từ chối.
- File `vault.key` và `servers.md.enc` luôn chmod 600, thư mục `.ssh-vault/` chmod 700.
- Không ghi plaintext ra đĩa: `decrypt` chỉ in ra stdout.
- Không in đầy đủ password ra chat/output cuối.
- Không đặt vault trong `_tmp/`, memory, hay thư mục home chung.

## Giới hạn (minh bạch)

`vault.key` nằm cùng thư mục project với `servers.md.enc`. Cơ chế này chống lộ khi
vô tình commit/push/chia sẻ file, nhưng ai có cả thư mục project thì vẫn giải mã được.
Vì vậy: **không zip/upload cả thư mục project**. Nếu muốn chặt hơn sau này có thể
chuyển `vault.key` vào Keychain hoặc ra ngoài project.

## Liên quan

- Skill `project-standardize`: bước SSH trong pipeline "chuẩn hoá dự án".
- Skill `ssh-no-hang`: tránh SSH treo khi chạy tác vụ dài.
- Skill `env-configuration`: quản lý `.env` và secret khác.

