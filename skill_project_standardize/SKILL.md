---
name: project-standardize
description: "Chuẩn hoá dự án toàn diện (one-shot). Trigger: chuẩn hoá dự án, chuẩn hoá project, chuẩn hoá all, standardize project, setup chuẩn dự án, audit project. Gom các bước: cấu trúc code, convention, env & secret, SSH vault, develop docs, version, git hygiene. Chỉ audit/điền thiếu, không tự commit/push/tag."
argument-hint: "[full|check|docs|ssh|version|git]"
metadata:
  author: duyvo26
  version: "1.0.1"
---

# Skill: Project Standardize — Chuẩn hoá dự án toàn diện

## Mục tiêu

Một câu "chuẩn hoá dự án" chạy trọn bộ chuẩn hoá, thay vì phải gọi từng skill.
Idempotent: chạy lại chỉ bổ sung phần thiếu, không phá code đang chạy.
Không tự commit / push / tag / release.

## Khi nào dùng

- Người dùng nói "chuẩn hoá dự án", "chuẩn hoá project", "chuẩn hoá all",
  "standardize project", "setup chuẩn dự án", "audit project".
- Các câu "chuẩn hoá develop docs", "chuẩn hoá version", "chuẩn hoá ssh server"
  là bước lẻ của pipeline này.

## Pipeline (chạy theo thứ tự)

### 0. Detect (chỉ đọc)
- Xác định project root (git root hoặc cwd), stack, trạng thái git.
- Liệt kê cái đã có / còn thiếu → in checklist ngắn.

### 1. Cấu trúc & convention code
- Kiểm tra layout chuẩn, file header, naming/docstring/type hint.
- Chỉ sửa chuẩn nhỏ khi thiếu; **không** càn quét rewrite code.
- Skills: `project-structure`, `coding-conventions`.

### 2. Env & secret hygiene
- `.env.example` đủ biến; `.env`, `_tmp/`, `.ssh-vault/` được gitignore.
- Không có secret nào bị track.
- Skill: `env-configuration`.

### 3. SSH vault
- Bootstrap `.ssh-vault/` (vault.key + servers.md.enc) nếu chưa có.
- Ưu tiên MCP-first: nếu MCP `nodebase` đã kết nối (tool `ssh_search`/`ssh_list_servers`), tra và ghi thông tin server qua MCP (`skill: nodebase-mcp`) trước; nếu chưa có MCP thì fallback `.ssh-vault/` theo skill `ssh-server-inventory` và hướng dẫn cấu hình MCP cho lần sau. Không đưa secret qua MCP.
- Quét nguồn sẵn có trong project (`.env`, docker-compose, README) để điền;
  phần thiếu hỏi người dùng 1 lần.
- Thêm mục SSH ngắn vào `AGENTS.md` (không chứa secret).
- Skill: `ssh-server-inventory`.

### 4. Develop Docs
- Tạo/cập nhật bộ docs theo loại dự án: README, AGENTS, PROJECT_STATUS, TASKS,
  ROADMAP, CHANGELOG, KNOWN_ISSUES, docs/ARCHITECTURE, TECHNICAL_SPECIFICATION,
  DATABASE, API_DOCUMENTATION, DEVELOPMENT_GUIDE, DEPLOYMENT, map.md.
- Chỉ ghi những gì có thật trong source (không bịa API/schema).
- Skills: `develop-docs`, `readme-writing`, `codebase-mapper`.

### 5. Version
- Phát hiện file version (package.json, pyproject.toml, VERSION, Cargo.toml...).
- Đảm bảo nhất quán; CHANGELOG có mục version hiện tại + Unreleased.
- Đề xuất bump (patch/minor/major) dựa trên thay đổi, **không** tự tag/push/release.
- Skill: `release-skills`.

### 6. Git hygiene
- Kiểm tra `.gitignore`, không có secret tracked.
- Gợi ý commit message theo conventional commits.
- **Không** tự commit/push.
- Skill: `git-workflow`.

### 7. Báo cáo
- Bảng: bước nào đã làm / bỏ qua / file tạo mới / cảnh báo bảo mật / việc còn lại.

## Quy tắc

- Không hỏi nhiều: tự chạy tối đa, chỉ hỏi khi thật sự thiếu thông tin.
- Không phá code đang chạy; docs chỉ ghi đúng những gì có thật.
- Không tự commit / push / tag / upload.
- Idempotent: chạy lại chỉ bổ sung phần thiếu.

## Liên quan

- `ssh-server-inventory`, `develop-docs`, `release-skills`, `project-structure`,
  `env-configuration`, `coding-conventions`, `readme-writing`, `codebase-mapper`,
  `git-workflow`.

