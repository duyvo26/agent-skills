---
name: aapanel-management
description: "Quản trị aaPanel / Baota Panel, Triển khai Ứng dụng (Python, Node.js, Go, Java, Web Tĩnh), Quản lý Reverse Proxy, Di chuyển Supervisor sang Python Project & Xử lý Lỗi Chuyên sâu (502 Bad Gateway, Kẹt Port, Path Collision Bug, Debug Reload Traps, Project báo Stopped dù đang chạy, database is locked, panel 404). Actions: setup, deploy, migrate, troubleshoot, fix, optimize. Keywords: aapanel, baota, btpanel, python project, start_aa.sh, BT_PYTHON_SERVICE_SID, nodejs project, pm2, supervisor migration, python project stopped, database is locked, panel port, admin path, reverse proxy, 502 bad gateway, werkzeug debug trap, path collision, bt reload"
argument-hint: "[deploy|migrate|troubleshoot] [project-name]"
metadata:
  author: duyvo26
  version: "1.1.0"
  updated: "2026-12-07"
  changelog: "1.1.0: bổ sung start_aa.sh, cơ chế trạng thái Python project (SID env), Node.js/PM2, xử lý database is locked do I/O, đổi path project sang ổ mới"
---

# Skill: aaPanel / Baota Panel Management & Production Operations

## Mục tiêu

Cung cấp chuẩn mực kiến trúc, quy tắc triển khai, di chuyển dịch vụ (Supervisor sang Python Project), và cẩm nang xử lý sự cố chuyên sâu trên **aaPanel (Baota Panel)** chạy trên máy chủ Linux vật lý hoặc Proxmox LXC Container / VM.

> Phiên bản 1.1.0 cập nhật từ sự cố thực tế 2026-12-06/07: xoá/gắn lại ổ cứng, đổi path project Python sang ổ mới, project báo Stopped dù đang chạy, panel báo `database is locked`.

---

## 1. Kiến trúc Quản lý Dự án của aaPanel

### 1.1 Bảng đường dẫn quan trọng

| Thành phần | Đường dẫn |
|---|---|
| CSDL trung tâm của panel | `/www/server/panel/data/default.db` (bảng `sites`) |
| Cổng panel | `/www/server/panel/data/port.pl` (không mặc định là 8888) |
| Safe path (đường dẫn bảo mật) | `/www/server/panel/data/admin_path.pl` |
| Panel webserver (nginx-based) | `/www/server/panel/webserver/` (proxy tới `unix:/tmp/panel.sock`) |
| Supervisor plugin | `/www/server/panel/plugin/supervisor/config.json` + `profile/*.ini` |
| Root Python project manager | `/www/server/python_project` |
| Script khởi chạy project | `/www/server/python_project/vhost/scripts/<project>_cmd.sh` |
| Env riêng của project | `/www/server/python_project/vhost/env/<project>.env` |
| PID file | `/www/server/python_project/vhost/pids/<project>.pid` |
| Log project | `/www/wwwlogs/python/<project>/error.log` |
| Log service (nhiều service/project) | `/www/server/python_project/service/<project>/<service>.log` |
| Môi trường ảo dùng chung | `/www/server/pyporject_evn/versions/` (hoặc `.venv` trong project) |
| Node.js runtime | `/www/server/nodejs/<version>/bin/{node,npm,yarn,pnpm,pm2}` |
| Node.js meta | `/www/server/nodejs/vhost/{scripts,pids,pm2_configs,logs}` |
| Log Node.js | `/www/wwwlogs/nodejs/<project>.log` |

### 1.2 Cơ chế Vận hành của Python Project Manager

- **CSDL:** bảng `sites` trong `default.db`, dòng có `project_type = 'Python'`; cột `project_config` là **chuỗi JSON** gồm:
  `pjname`, `path`, `stype` (`command` / `wsgi` / `asgi` / `uwsgi` / `gunicorn`), `vpath` (thư mục venv), `python_bin`, `project_cmd`, `user`, `version`, `auto_run`, `env_list`, `env_file`, `requirement_path`, `framework`...
- **Một project có thể có nhiều service**; service chính tên `main`. PID/log từng service nằm trong `/www/server/python_project/service/<project>/`.
- **Trạng thái chạy** không chỉ dựa vào PID file; xem Mục 4.

### 1.3 Cơ chế Node.js Project Manager

- Cũng lưu trong bảng `sites` với `project_type = 'Node'`; `project_config` JSON gồm:
  `project_name`, `project_cwd`, `project_script`, `nodejs_version`, `port`, `run_user`, `max_memory_limit`, `bind_extranet`, `domains`, `is_power_on`, `log_path`, `watch`.
- **Chạy bằng PM2** (binary `/www/server/nodejs/<version>/bin/pm2`), mỗi user có `PM2_HOME` riêng.
- `project_script` là lệnh khởi chạy (npm script hoặc lệnh `pm2 start ...`). Khi Stop, panel thay `pm2 start` → `pm2 stop` nếu script là lệnh pm2.
- Tự chạy sau reboot bằng `pm2 startup` + `pm2 save` (systemd service `pm2-<user>`).

---

## 2. `start_aa.sh` — vai trò và hợp đồng khởi chạy

`start_aa.sh` **không phải file hệ thống của aaPanel**. Nó là script khởi chạy do người triển khai đặt trong thư mục project, và được khai báo ở `project_config.project_cmd` (ví dụ `bash start_aa.sh`).

### 2.1 aaPanel gọi nó thế nào

Khi bấm Start (hoặc `ServiceManager.start_project()`), panel dựng shell:

```bash
export PATH=<venv>/bin:<project_dir>:/bin:/sbin:/usr/bin:...
export BT_PYTHON_SERVICE_SID=<hash>
source <venv>/bin/activate
source /www/server/python_project/vhost/env/<project>.env
cd <project_dir>
nohup bash start_aa.sh &>> /www/wwwlogs/python/<project>/error.log &
echo $! > /www/server/python_project/vhost/pids/<project>.pid
```

File snapshot tương ứng: `/www/server/python_project/vhost/scripts/<project>_cmd.sh`. Nếu đổi path project, phải cập nhật cả `vhost/env/<project>.env` (và file `_cmd.sh` nếu còn dùng) — nếu không PATH/log vẫn trỏ chỗ cũ.

### 2.2 Vai trò của `exec` (bắt buộc)

PID mà panel ghi là PID của tiến trình `bash start_aa.sh`. Nếu script không `exec`, bash kết thúc → Python thành orphan, PID file trỏ tiến trình chết → **panel báo Stopped / bấm Stop không tắt được**.

Mẫu chuẩn cho Python (uvicorn):

```bash
#!/bin/bash
# start_aa.sh - aaPanel goi script nay tu project_cmd
cd "$(dirname "$0")" || exit 1
source .venv/bin/activate
exec .venv/bin/python -m uvicorn app.main:app --host 0.0.0.0 --port 29260 --workers 1
```

Ghi nhớ:
- `cd "$(dirname "$0")"` để chạy đúng thư mục dù gọi qua symlink.
- `exec` để PID bash được thay bằng PID python.
- Không thêm `nohup`/`&` trong `start_aa.sh` — panel đã `nohup` bên ngoài; thêm vào sẽ tạo process cháu và hỏng PID.

---

## 3. Tạo / di chuyển project

### 3.1 Tạo Python project (UI là chuẩn)

1. Panel → **Python Project** → Add: chọn thư mục, venv (`.venv` hoặc env hệ thống), command `bash start_aa.sh`, user, auto-run.
2. Không sửa DB khi panel đang chạy. Nếu buộc phải sửa: `bt stop` → backup → sửa → `bt start`.
3. Gọi nội bộ API tạo project (nếu cần tự động hoá): `/v2/project/python/CreateProject`; các trường tối thiểu: `pjname`, `port`, `stype`, `path`, `python_bin` (phải tồn tại), tuỳ chọn `project_cmd`, `user`, `auto_run`, `vpath`.

### 3.2 Tạo Node.js project

1. Panel → **Node Project** → Add: chọn `project_cwd` (có `package.json`), Node version, run user, port, `project_script` (ví dụ `dev` hoặc lệnh pm2).
2. Panel tự dùng PM2; kiểm tra `pm2 list` theo đúng user/`PM2_HOME`.
3. Bật auto-start: `pm2 startup` + `pm2 save` (panel có nút tương ứng).

### 3.3 Đổi path project sang ổ mới (đã kiểm chứng)

Khi move project sang ổ mới (ví dụ `/mnt/DISK_AI_MODELS/api_Real-ESRGAN`), cần cập nhật **đồng bộ 4 chỗ**, nếu không panel vẫn trỏ path cũ:

1. `sites.path` (dòng project trong `default.db`).
2. `sites.project_config`: `path`, `vpath`, `python_bin`.
3. `/www/server/panel/data/python_project_name2env.txt` (dòng `<project>:<venv>`).
4. `/www/server/panel/data/python_project_env.json` (entry `bin_path`, `activate_sh`, ...).

Quy trình an toàn:

```bash
systemctl stop btpanel            # hoac bt stop - chi dung panel, khong dung web/mysql
cp -a /www/server/panel/data/default.db /root/default.db.bak.$(date +%s)
# sua DB + 2 file env bang python/sed
systemctl start btpanel
```

Sau khi đổi path:
- Giữ **symlink** từ path cũ → path mới trong giai đoạn chuyển tiếp để script/config cũ vẫn chạy.
- Start lại project **qua panel** (Mục 4.2) để panel ghi PID + SID mới.
- Kiểm tra `curl` endpoint và `df` ổ mới.

---

## 4. Trạng thái chạy & vòng đời project

### 4.1 Panel xác định "Running" thế nào

1. Đọc PID file `<project>.pid`; nếu PID còn sống → Running.
2. Nếu không, quét tiến trình theo **biến môi trường `BT_PYTHON_SERVICE_SID`** (mỗi project một hash).
3. Fallback: quét theo `exe` chứa `vpath` **và** `cwd` bắt đầu bằng `path` (chỉ với `stype = command`).

### 4.2 Bẫy: project đang chạy nhưng panel báo Stopped

Nguyên nhân điển hình:
- Start **thủ công** (`nohup python ...`, `./start_aa.sh`) → không có `BT_PYTHON_SERVICE_SID`.
- Venv python là symlink nên `/proc/<pid>/exe` resolve ra `/usr/bin/python3.x`, không chứa đường dẫn venv → fallback theo `exe` thất bại.

Cách xử lý đúng: dừng tiến trình thủ công rồi start **qua panel**:

```bash
# 1) dung process thu cong (tim PID bang ss/lsof)
kill <pid>
# 2) start qua ServiceManager cua panel
cd /www/server/panel && ./pyenv/bin/python3 - <<'PY'
import sys, time
for p in ["/www/server/panel", "/www/server/panel/class",
          "/www/server/panel/class_v2", "/www/server/panel/mod"]:
    sys.path.insert(0, p)
from mod.project.python.serviceMod import ServiceManager
m = ServiceManager.new_mgr("<project>")
m.start_project()
time.sleep(5)
from class_v2.projectModelV2.pythonModel import main as PyModel
print("run_state:", PyModel().get_project_run_state("<project>"))
PY
```

Kỳ vọng: `run_state` trả `[pid]`, PID file được ghi, panel hiện Running.

### 4.3 Stop / Restart

- Dùng nút panel hoặc `ServiceManager.new_mgr("<project>").stop_project()`.
- Không `pkill -f uvicorn` chung chung — dễ giết nhầm project khác.

### 4.4 Bẫy: PID file lệch → panel báo Stopped dù process đang chạy

**Nguyên nhân:** PID file `<project>.pid` chứa PID cũ (process đã chết), nhưng process mới đang chạy với PID khác. Panel đọc PID file → PID không còn sống → báo Stopped.

**Khi nào xảy ra:**
- Start process **thủ công** (`nohup python ...`, `./start_aa.sh`) → PID file không được cập nhật.
- Process crash và tự restart (systemd/supervisor) → PID thay đổi nhưng file cũ.
- Kill process rồi start lại qua panel nhưng panel không ghi PID mới (bug).

**Chẩn đoán:**
```bash
# PID trong file
cat /www/server/python_project/vhost/pids/<project>.pid
# PID thực tế đang listen port
ss -ltnp | grep <PORT>
# So sánh: nếu khác → lệch
```

**Khắc phục:**
```bash
# Cập nhật PID file với PID thực tế
echo <actual_pid> > /www/server/python_project/vhost/pids/<project>.pid
# Verify
cd /www/server/panel && ./pyenv/bin/python3 -c '
import sys
for p in ["/www/server/panel", "/www/server/panel/class", "/www/server/panel/class_v2"]:
    sys.path.insert(0, p)
from class_v2.projectModelV2.pythonModel import main as PyModel
print("run_state:", PyModel().get_project_run_state("<project>"))
'
```

**Phòng tránh:**
- Luôn start qua panel UI hoặc `ServiceManager.start_project()` để PID file tự động đúng.
- Nếu start thủ công, nhớ update PID file ngay sau.
- `start_aa.sh` phải dùng `exec` để PID bash = PID python (panel track đúng).

---

## Quy tắc

## 5. Sự cố thường gặp & cách khắc phục

### 5.1 `database is locked` khi mở Python Project

Triệu chứng: `POST /v2/project/python/GetProjectList` trả `db query error:error: database is locked`.

Chẩn đoán:

```bash
ls -l /www/server/panel/data/default.db*
lsof /www/server/panel/data/default.db
ps -eo pid,ppid,stat,etime,cmd | grep task_script.py
cat /proc/<pid>/stack          # neu process o trang thai D
cat /proc/diskstats            # so sanh 2 lan: I/O co tang khong
grep -E "^(Dirty|Writeback):" /proc/meminfo
```

Nguyên nhân thường gặp:
- Process con `task_script.py project_daemon_service` kẹt trạng thái `D`, giữ write-lock SQLite.
- Ổ root chậm/treo (jbd2 kẹt, throughput vài chục KB/s) → transaction không commit được. **Không phải DB hỏng.**

Khắc phục tức thời:

```bash
kill -9 <pid_task_script>
ls -l /www/server/panel/data/default.db-journal     # phai bien mat (rollback)
python3 -c "import sqlite3;c=sqlite3.connect('/www/server/panel/data/default.db',timeout=3);c.execute('begin immediate');c.execute('rollback');print('DB_WRITABLE')"
```

Sau đó xử lý gốc: kiểm tra storage host (SMART/queue/Proxmox), tránh ghi nặng; cân nhắc reboot VM khi `Dirty` thấp.
Luôn backup DB trước khi sửa: `/root/default.db.bak.*`.

### 5.2 Panel trả 404 / không vào được

- Cổng thật đọc từ `data/port.pl` (ví dụ `30466`, không phải 8888).
- aaPanel 8 dùng **safe path** trong `data/admin_path.pl`; gọi `/` hoặc `/login` có thể trả 404 là bình thường, phải vào `http://<ip>:<port><safe_path>`.
- Panel chạy sau webserver nội bộ proxy `unix:/tmp/panel.sock`; kiểm tra `bt status`, `bt reload`.
- Nếu panel API (`/v2/...`) lỗi, xem `/www/server/panel/logs/error.log`.

### 5.3 Bug Core aaPanel: Nhận Nhầm Tiền Tố Đường Dẫn (Path Prefix Collision)

- **Triệu chứng:** dự án `/www/code` bấm Start không chạy, bấm Stop lại tắt `/www/code_emini`.
- **Nguyên nhân:** `pythonModel.py` kiểm tra `i.cwd().startswith(path.rstrip("/"))`; `"/www/code_emini".startswith("/www/code")` là `True`.
- **Khắc phục:** đổi điều kiện thành so khớp tuyệt đối hoặc thêm `/`:
  ```python
  if v_path in i.exe() and (i.cwd() == path.rstrip("/") or i.cwd().startswith(path.rstrip("/") + "/")):
  ```
  Sau đó `bt reload`.

### 5.4 Kẹt port do Flask Werkzeug reloader (`debug=True`)

- `debug=True` sinh tiến trình watcher; Stop chỉ kill cha, con giữ port.
- Production: `debug=False` / `use_reloader=False`; nếu kẹt: `pkill -9 -f <script_name>` rồi start lại qua panel.

### 5.5 502 Bad Gateway trên Reverse Proxy

1. `ss -ltnp | grep <PORT>` xem backend có LISTEN.
2. `curl -I http://127.0.0.1:<PORT>` tại máy chủ.
3. Nếu app chạy SSL riêng (cert.pem/key.pem) → upstream phải là `https://<IP>:<PORT>`.
4. Kiểm tra log app: `/www/wwwlogs/python/<project>/error.log` hoặc `/www/wwwlogs/nodejs/<project>.log`.

### 5.6 Project không tự chạy sau reboot

- Python: bật `auto_run` trong project_config; kiểm tra service `btpanel` (systemd) và `task_script.py project_daemon_service` có chạy.
- Node: `pm2 startup` + `pm2 save`; kiểm tra `systemctl status pm2-<user>`.

---

## 6. Backup / Restore panel DB

```bash
# backup
cp -a /www/server/panel/data/default.db /root/default.db.bak.$(date +%Y%m%d_%H%M)
# restore (panel da dung)
systemctl stop btpanel
cp -a /root/default.db.bak.<ts> /www/server/panel/data/default.db
systemctl start btpanel
```

Nên backup kèm: `python_project_name2env.txt`, `python_project_env.json`, `/www/server/python_project/vhost/`.

---

## 7. Bảng Tra cứu Lệnh Nhanh

| Thao tác | Câu lệnh |
|---|---|
| Khởi động lại panel | `bt reload` hoặc `systemctl restart btpanel` |
| Xem trạng thái panel | `bt status` |
| Cổng panel thật | `cat /www/server/panel/data/port.pl` |
| Safe path panel | `cat /www/server/panel/data/admin_path.pl` |
| Xem login admin | `bt 14` |
| Đổi mật khẩu admin | `bt 5` |
| Sửa lỗi / cập nhật panel | `bt 16` |
| Port đang listen | `ss -ltnp` |
| Ai giữ DB panel | `lsof /www/server/panel/data/default.db` |
| Log project Python | `tail -f /www/wwwlogs/python/<project>/error.log` |
| Log service Python | `tail -f /www/server/python_project/service/<project>/main.log` |
| PID project Python | `cat /www/server/python_project/vhost/pids/<project>.pid` |
| Kiểm tra trạng thái bằng code panel | `PyModel().get_project_run_state("<project>")` |
| Start project qua panel | `ServiceManager.new_mgr("<project>").start_project()` |
| Log Node | `tail -f /www/wwwlogs/nodejs/<project>.log` |
| PM2 (đúng user) | `PM2_HOME=<home> /www/server/nodejs/<ver>/bin/pm2 list` |
