---
name: openproject-project-setup
description: "Hướng dẫn kết nối dự án với OpenProject (self-hosted, OpenProject 18+) để cấu hình quy trình, trạng thái, workflow, thành viên, phiên bản/milestone và tiến độ; kết nối AI agent qua MCP/API. Dùng khi: tạo project OpenProject, kết nối dự án với phần mềm quản lý công việc, cấu hình quy trình/tiến độ, thiết lập workflow, tạo work package bằng agent, cấu hình MCP OpenProject. Keywords: openproject, openproject mcp, kết nối openproject, cấu hình quy trình, cấu hình tiến độ, workflow, status, % complete, task-internal.adhightech.com, work package, project setup, MCP server."
argument-hint: "[setup|connect|workflow|progress|mcp]"
metadata:
  author: duyvo26
  version: "1.0.0"
---

# Skill: OpenProject Project Setup — Kết nối dự án, cấu hình quy trình & tiến độ

## Mục tiêu

Hướng dẫn agent/team đưa một dự án lên OpenProject đúng chuẩn: tạo project, phân quyền thành viên,
cấu hình loại công việc + trạng thái + workflow, thiết lập cách tính tiến độ, milestone/version,
và kết nối AI agent qua MCP/API để tạo/cập nhật công việc.

## Khi nào dùng

- Người dùng nói: "kết nối dự án với OpenProject", "tạo project trên OpenProject",
  "cấu hình quy trình/tiến độ", "set workflow/status", "cho agent quản lý task trên OpenProject".
- Cần thiết lập MCP server hoặc API token để agent tạo/cập nhật work package, comment, relation, time entry.

## Instance mặc định (ADHIGHTECH)

| Thành phần | Giá trị |
|---|---|
| Web UI | `https://task-internal.adhightech.com` |
| REST API | `https://task-internal.adhightech.com/api/v3` |
| MCP endpoint | `https://task-internal.adhightech.com/mcp` |
| Phiên bản | OpenProject 18.0.3 Community (hỗ trợ MCP cho mọi user) |
| Ngôn ngữ / múi giờ mặc định | English (`en`) / `Asia/Ho_Chi_Minh` (UTC+7) |
| Đăng ký | Tự đăng ký, tự kích hoạt; mọi user có quyền `add_project` |
| Vai trò khi tạo project | Người tạo mặc định nhận **Project admin** |

Không hardcode token/secret vào code, tài liệu hay commit. Dùng biến môi trường
`OPENPROJECT_URL`, `OPENPROJECT_API_TOKEN`, hoặc cấu hình MCP phía client.

## Pipeline triển khai

### 0. Khảo sát dự án (hỏi 1 lần, tối đa các mục cần thiết)

Xác định nhanh:

1. Tên dự án, mã identifier (slug không dấu, không trùng), mục tiêu/mô tả ngắn.
2. Thành viên + vai trò (Project admin, Member/Work package editor, Reader, Work package viewer/commenter...).
3. Quy trình công việc: các trạng thái chính (New → In progress → Review → Done/Closed...)
   và ai được chuyển trạng thái nào.
4. Loại công việc cần bật (Task, Bug, Feature, Milestone...) và module cần dùng
   (Work packages, Boards, Gantt, Calendar, Wiki, Meetings, Time tracking...).
5. Cách tính tiến độ: theo trạng thái, hay theo `% Complete` nhập tay; tổng tiến độ tính
   trung bình đơn giản hay weighted by work.
6. Milestone/version + ngày bắt đầu/kết thúc dự kiến.
7. Có dùng AI agent qua MCP không, ai sẽ tạo token.

Nếu người dùng đã cung cấp rõ thì không hỏi lại; mặc định dùng chuẩn công ty bên dưới.

### 1. Kết nối tài khoản & kiểm tra

- Tạo token: **My account → Access tokens → API token** (token chỉ hiển thị 1 lần).
- Biến môi trường gợi ý:

```bash
export OPENPROJECT_URL="https://task-internal.adhightech.com"
export OPENPROJECT_API_TOKEN="<API_TOKEN>"
```

- Kiểm tra kết nối API:

```bash
curl -skS -H "Authorization: Bearer $OPENPROJECT_API_TOKEN" \
  "$OPENPROJECT_URL/api/v3/users/me"
```

- Cấu hình MCP client (token tối thiểu quyền của user sở hữu token):

```json
{
  "mcpServers": {
    "openproject": {
      "type": "http",
      "url": "https://task-internal.adhightech.com/mcp",
      "headers": { "Authorization": "Bearer <API_TOKEN>" }
    }
  }
}
```

Kiểm tra MCP: `initialize` và `tools/list` trả HTTP 200; server `openproject_mcp`, protocol `2025-03-26`.

### 2. Tạo project

- **Web UI**: `+ New project` (người đăng ký đã được cấp quyền tạo project).
- **REST API** (dùng khi tự động hoá, không dùng token admin cho dự án thường):

```bash
curl -skS -X POST "$OPENPROJECT_URL/api/v3/projects" \
  -H "Authorization: Bearer $OPENPROJECT_API_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"name":"Tên dự án","identifier":"ten-du-an"}'
```

Lưu ý: MCP OpenProject 18.0.3 **không có tool tạo/sửa project**; agent dùng API/Web UI để tạo project,
sau đó dùng MCP để quản lý work package trong project.

### 3. Cấu hình phạm vi & thành viên (project settings)

Vào **Project → Settings**:

- **General**: mô tả, public/private, trạng thái dự án.
- **Modules**: chỉ bật module thực sự dùng để giao diện gọn (Work packages, Boards, Gantt,
  Calendar, Wiki, Meetings, Time tracking...).
- **Work packages → Types**: chỉ giữ các loại công việc phù hợp dự án.
- **Members**: thêm thành viên và chọn role tối thiểu đủ quyền; tránh cấp Project admin tràn lan.
- **Versions**: tạo milestone/release có ngày bắt đầu/kết thúc để theo dõi tiến độ theo mốc.

### 4. Cấu hình quy trình (workflow)

OpenProject 18 quản lý workflow theo **role + type/variant**; có workflow dùng chung và workflow
riêng cho từng project.

1. **Admin → Work packages → Statuses**: tạo/sửa/sắp xếp trạng thái; đặt **% Complete mặc định**
   (`default_done_ratio`) và đánh dấu trạng thái đóng (closed) nếu có.
2. **Admin → Work packages → Types**: tạo/chỉnh loại công việc và variant; gán workflow cho variant.
3. **Admin → Workflows**: tạo workflow (hoặc copy từ workflow mẫu), mở ma trận chuyển trạng thái
   theo role/type; tick các chuyển tiếp hợp lệ (kể cả tab author/assignee nếu có), thêm/bớt status.
4. **Quy trình riêng cho một dự án** (khi dự án khác chuẩn công ty):
   **Project → Settings → Work packages → Types → chọn type/variant → tab Workflow**;
   ưu tiên tạo/copy workflow riêng thay vì sửa workflow toàn cục đang dùng cho dự án khác.

Checklist workflow: mỗi trạng thái có đường ra; trạng thái đóng không quay lại ngoài ý muốn;
role thành viên được phép chuyển đúng trạng thái; không xoá status đang được dùng khi chưa map thay thế.

### 5. Cấu hình tiến độ

Vào **Admin → Work packages → Progress tracking**:

| Nhóm thiết lập | Lựa chọn | Khi dùng |
|---|---|---|
| Cách tính % Complete | **Status-based** (`work_package_done_ratio=status`) | Tiến độ lấy theo `default_done_ratio` của status; đội chỉ cần đổi trạng thái |
| | **Field-based** (`work_package_done_ratio=field`) | Người làm tự nhập `% Complete` / `remaining_hours`; kiểm soát chi tiết hơn |
| Tổng % hoàn thành cấp cha | **Weighted by work** (`work_weighted_average`) | Có estimate/remaining hours, phản ánh khối lượng công việc |
| | **Simple average** (`simple_average`) | Các task tương đương nhau, không cần nhập công |
| Khi status closed | **No change** / **Automatically set to 100%** | Chọn set 100% nếu muốn đóng task là hoàn thành 100% |

Khuyến nghị chuẩn: dùng status-based với thang % rõ ràng (ví dụ New 0%, In progress 50%,
Review 80%, Done 100%); nếu cần tiến độ chi tiết theo giờ thì chuyển field-based và nhập
`estimated_hours` / `remaining_hours` / `% Complete`.

Cấu trúc theo dõi tiến độ:

- Chia project thành **milestone/version** và work package cha → con (subtasks).
- Dùng **Gantt** cho kế hoạch/đường găng, **Boards** cho Kanban, **Work packages table** để lọc
  theo status/assignee/version và xem `% Complete` / `Total % complete`.
- Cập nhật đều đặn: status hoặc % complete, ngày due date, assignee, remaining work.

### 6. Vận hành bằng AI agent qua MCP

Bộ tool OpenProject 18.0.3 (25 tools) nhóm chính:

- Đọc/tìm: `current_user`, `search_projects`, `list_types`, `list_statuses`, `search_work_packages`,
  `search_users`, `search_versions`, `search_custom_fields`, `search_labels`, `search_time_entries`.
- Ghi work package: `get_work_package_form`, `create_work_package`, `update_work_package`,
  `create_work_package_comment`, `list_work_package_comments`.
- Quan hệ: `list_work_package_relations`, `create_work_package_relation`,
  `update_work_package_relation`, `delete_work_package_relation`.
- Time entry: `create_time_entry`, `update_time_entry`, `delete_time_entry`.

Quy tắc bắt buộc khi agent thao tác:

1. `search_projects` để lấy đúng project ID/identifier (không tự đoán ID).
2. `list_types` / `list_statuses` hoặc `search_versions` để lấy ID hợp lệ.
3. **Luôn gọi `get_work_package_form`** (`project_id` + `type_id` khi tạo mới;
   `work_package_id` khi cập nhật) trước `create_work_package` / `update_work_package`:
   form cho biết field bắt buộc, allowed values, template mô tả.
4. `update_work_package` phải gửi `lockVersion` mới nhất từ work package vừa đọc;
   nếu conflict → đọc lại rồi áp dụng lại thay đổi.
5. Dùng `displayId` (ví dụ `PROJ-42`) hoặc numeric ID đúng như tool mô tả; `search_work_packages`
   trả tối đa 40 dòng/lần, dùng `page` để lấy tiếp, `level_of_detail=full` khi cần đủ field.
6. Không tự ý xoá dữ liệu/destructive action khi người dùng chưa xác nhận; báo lại thay đổi đã làm.
7. Token test tạo trong lúc kiểm thử phải được thu hồi sau khi xong; không in token ra log/report.

Payload work package (APIv3 / `data` của MCP) dạng chuẩn:

```json
{
  "subject": "Viết API đăng nhập",
  "description": { "format": "markdown", "raw": "Mô tả công việc..." },
  "_links": {
    "type": { "href": "/api/v3/types/<TYPE_ID>" },
    "status": { "href": "/api/v3/statuses/<STATUS_ID>" },
    "assignee": { "href": "/api/v3/users/<USER_ID>" },
    "version": { "href": "/api/v3/versions/<VERSION_ID>" }
  }
}
```

### 7. Kiểm tra & bàn giao

- `GET /api/v3/projects/<id>` hoặc `search_projects` xác nhận project tồn tại đúng tên/identifier.
- Kiểm tra types/status/version đã bật trong project; thử tạo 1 work package mẫu rồi cập nhật
  trạng thái/% complete/milestone để xác nhận workflow và tiến độ hoạt động.
- Kiểm tra agent MCP: `initialize` + `tools/list` HTTP 200; gọi `search_projects` bằng token user.
- Bàn giao ngắn gọn: URL project, identifier/ID, loại công việc + trạng thái + workflow đang dùng,
  cách tính tiến độ, milestone, danh sách thành viên/role, cách kết nối MCP (không kèm token).

## Bẫy thường gặp

- **Nhầm MCP tạo được project**: bản 18.0.3 chỉ có tool cho work package/comment/relation/time entry;
  tạo project và cấu hình workflow/progress phải qua Web UI hoặc API/admin.
- **Sửa workflow toàn cục** làm ảnh hưởng dự án khác → tạo workflow riêng hoặc gán theo project variant.
- **Type chưa bật trong project** → `get_work_package_form` báo type không khả dụng.
- **Quên `lockVersion`** khi update qua MCP/API → 409 conflict; đọc lại work package rồi cập nhật.
- **Cấp quyền quá rộng**: dùng role tối thiểu; Project admin chỉ cho người quản trị dự án.
- **Lộ token** trong log, screenshot, commit hoặc file docs → luôn dùng env/secret store.

## Báo cáo sau khi làm

Nêu rõ: đã khảo sát gì; project/identifier đã tạo; cấu hình quy trình (status, type, workflow,
progress mode, version); thành viên/role; cách agent kết nối MCP; kết quả kiểm tra; việc còn làm.
