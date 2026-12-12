---
name: aapanel-management
description: "Quản trị aaPanel / Baota Panel, Triển khai Ứng dụng (Python, Node.js, Go, Java, Web Tĩnh), Quản lý Reverse Proxy, Di chuyển Supervisor sang Python Project & Xử lý Lỗi Chuyên sâu (502 Bad Gateway, Kẹt Port, Path Collision Bug, Debug Reload Traps, Project báo Stopped dù đang chạy, database is locked, panel 404). Actions: setup, deploy, migrate, troubleshoot, fix, optimize. Keywords: aapanel, baota, btpanel, python project, start_aa.sh, BT_PYTHON_SERVICE_SID, nodejs project, pm2, supervisor migration, supervisorctl wildcard, orphan uvicorn, python project stopped, python_project_env.json, add_python_env, project prepping, project_daemon_failures, database is locked, panel port, admin path, reverse proxy, 502 bad gateway, werkzeug debug trap, path collision, bt reload"
argument-hint: "[deploy|migrate|troubleshoot] [project-name]"
metadata:
  author: duyvo26
  version: "1.2.0"
  updated: "2026-12-12"
  changelog: "1.2.0: thêm mục 3.4 checklist chuyển Supervisor -> Python Project (đã kiểm chứng trên 6 API thật); bổ sung 5.7 supervisorctl wildcard, 5.8 stop không nhả port do orphan uvicorn, 5.9 điều kiện ngầm khi tạo project bằng API, 5.10 venv chưa đăng ký registry, 5.11 prep bất đồng bộ chặn RemoveProject, 5.12 bỏ Supervisor đổi hành vi tự phục hồi, 5.13 mô tả project sites.ps"
---

# Skill: aaPanel / Baota Panel Management & Production Operations

## Mục tiêu

Cung cấp chuẩn mực kiến trúc, quy tắc triển khai, di chuyển dịch vụ (Supervisor sang Python Project), và cẩm nang xử lý sự cố chuyên sâu trên **aaPanel (Baota Panel)** chạy trên máy chủ Linux vật lý hoặc Proxmox LXC Container / VM.

> Phiên bản 1.2.0 cập nhật từ sự cố thực tế 2026-12-06/07: xoá/gắn lại ổ cứng, đổi path project Python sang ổ mới, project báo Stopped dù đang chạy, panel báo `database is locked`.
>
> 1.2.0 (2026-12-12): chuyển 6 API FastAPI từ Supervisor plugin sang Python Project trên aaPanel 8.0.2 thật, xoá 1 project cũ. Toàn bộ bẫy gặp phải đã thành mục 3.4 + 5.7–5.13.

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
| Registry môi trường Python | `/www/server/panel/data/python_project_env.json` (nguồn duy nhất `EnvironmentManager` đọc) |
| Hàng đợi khởi tạo project | `/www/server/python_project/prep/<project>.pid` (`script/py_project_env.py`) |
| Đếm lỗi auto-run | `/www/server/panel/data/project_daemon_failures/<project>.pl` (quá 10 → daemon bỏ project) |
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

### 3.4 Chuyển backend từ Supervisor sang Python Project (checklist thực chiến)

Đã kiểm chứng 2026-12-12 trên aaPanel 8.0.2: 6 API FastAPI đang chạy bằng Supervisor plugin → Python Project, không downtime kéo dài, giữ nguyên port nên nginx/upstream hai đầu không phải sửa.

**Nguyên tắc:** giữ nguyên `path` + `port` + `venv`. Chỉ đổi *cơ chế quản lý*, không đổi topology.

**Bước 0 — Khảo sát (đừng tin `.env`)**

```bash
for f in /www/server/panel/plugin/supervisor/profile/*.ini; do
  n=$(basename "$f" .ini)
  echo "$n | $(grep -m1 '^command=' "$f" | cut -d= -f2-) | $(grep -m1 '^directory=' "$f" | cut -d= -f2-)"
done
```

- Port thật đọc từ **`run_api.py`** (hoặc lệnh uvicorn), không đọc `.env`: rất nhiều project hardcode port trong `subprocess.run([...])` còn `.env` ghi giá trị khác.
- Xác nhận venv sống: `<path>/.venv/bin/python -V` và có `bin/uvicorn`.

**Bước 1 — Đăng ký venv vào registry của panel**

Panel **không** tự quét `.venv` trong project; phải nạp vào `/www/server/panel/data/python_project_env.json` (xem 5.10):

```bash
cd /www/server/panel && ./pyenv/bin/python3 - <<'PY'
import sys
for p in ["/www/server/panel", "/www/server/panel/class",
          "/www/server/panel/class_v2", "/www/server/panel/mod"]:
    sys.path.insert(0, p)
from mod.project.python.pyenv_tool import EnvironmentManager
print(EnvironmentManager.add_python_env("venv", "/www/project"))   # None = THANH CONG
PY
```

**Bước 2 — Viết `start_aa.sh` (exec uvicorn trực tiếp, không qua `run_api.py`)**

```bash
#!/bin/bash
cd "$(dirname "$0")" || exit 1
exec .venv/bin/python -m uvicorn app.main:app --host 0.0.0.0 --port <PORT> --workers 1
```

Không `nohup`, không `&` (panel đã nohup bên ngoài). Không gọi `python run_api.py` vì lớp `subprocess` sinh process cháu → xem 5.8.

**Bước 3 — Dừng Supervisor đúng cú pháp và kiểm tra port đã nhả**

```bash
SC="/www/server/panel/pyenv/bin/supervisorctl -c /etc/supervisor/supervisord.conf"
$SC stop "<group>:*"                 # BAT BUOC co ':*'  (xem 5.7)
ss -ltnp | grep ":<PORT> "           # phai RONG truoc khi tao project
```

Nếu vẫn LISTEN → orphan uvicorn, xử lý theo 5.8 (verify `cwd` trước khi kill).

**Bước 4 — Tạo project bằng panel API** (UI/AJAX dễ sai key; xem 5.9, 5.11)

```python
import sys
for p in ["/www/server/panel", "/www/server/panel/class",
          "/www/server/panel/class_v2", "/www/server/panel/mod"]:
    sys.path.insert(0, p)
from class_v2.projectModelV2.pythonModel import main as PyModel

class G(dict):                      # public.dict_obj KHONG set duoc key "python_bin/s"
    def __getattr__(self, k):
        try: return self[k]
        except KeyError: raise AttributeError(k)
    def __setattr__(self, k, v): self[k] = v

path, port = "/www/project", "21440"
g = G({"pjname": "api_x", "port": port, "stype": "command", "path": path,
       "python_bin": path + "/.venv/bin/python",
       "python_bin/s": path + "/.venv/bin/python",
       "user": "root", "project_cmd": "bash start_aa.sh",
       "auto_run": "1", "release_firewall": True})
print(PyModel().CreateProject(g))
```

**Bước 5 — Chờ prep chạy xong rồi mới verify** (prep là background)

```bash
cat /www/server/python_project/prep/<name>.pid          # con song = dang prep
ls  /www/server/python_project/vhost/scripts/<name>_cmd.sh
tail -f /www/wwwlogs/python/<name>/error.log
```

Verify 3 lớp: `get_project_run_state()` trả `[pid]` → `ss -ltnp` thấy port → `curl /docs` (hoặc route thật) trả 200.

**Bước 6 — Gỡ ini Supervisor (sau khi project mới đã chạy)**

```bash
cp -a /www/server/panel/plugin/supervisor/profile \
      /root/supervisor_profile_backup_$(date +%Y%m%d_%H%M)
rm -f /www/server/panel/plugin/supervisor/profile/<name>.ini
$SC reread && $SC update
$SC status                              # phai RONG
```

**Bước 7 — Test tự phục hồi thật** (đừng chỉ tin cấu hình)

```bash
kill $(cat /www/server/python_project/vhost/pids/<name>.pid)
# quet moi 5s: port song lai sau ~90s (daemon 120s) — xem 5.12
```

**Bước 8 — Nếu bỏ hẳn một project/site cũ**

`pythonModel.RemoveProject` / `nodejsModel.remove_project` + `nginx -s reload`. Xoá thư mục mà bỏ qua bước này sẽ để lại vhost có `root`/`proxy_pass` trỏ chỗ không còn → 500.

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

### 5.7 `supervisorctl` không nhận tên program

Triệu chứng: `supervisorctl status` liệt kê `api_360view:api_360view_00`, nhưng `supervisorctl stop api_360view` trả `ERROR (no such process)`.

Nguyên nhân: ini có `process_name=%(program_name)s_%(process_num)02d` → process group không trùng tên program. `reread`/`update` thì nhận tên group, còn `start`/`stop` cần chỉ rõ process.

```bash
supervisorctl -c /etc/supervisor/supervisord.conf stop  "api_360view:*"
supervisorctl -c /etc/supervisor/supervisord.conf start "api_360view:*"
```

Đừng kết luận "Supervisor không quản lý gì" khi thấy lỗi này.

### 5.8 Stop Supervisor không nhả port — orphan uvicorn (process cháu)

Triệu chứng: `status` đã STOPPED nhưng `ss` vẫn thấy port LISTEN; tạo Python Project cùng port bị `HintException: prot is used` (`_check_port` chạy `ss` ngay lúc tạo).

Nguyên nhân: `start.sh` kiểu
```bash
source .venv/bin/activate
python3 run_api.py        # va run_api.py: subprocess.run(["uvicorn", ...])
```
Supervisor chỉ kill process cha (`python run_api.py`), uvicorn là **cháu** nên vẫn giữ port.

Xử lý (verify trước khi kill, đừng `pkill` mò):

```bash
pid=$(ss -ltnpH "sport = :<PORT>" | grep -o 'pid=[0-9]*' | head -1 | cut -d= -f2)
readlink /proc/$pid/cwd                  # PHAI dung thu muc project
kill $pid                                # SIGTERM, uvicorn tat sach
while ss -ltn | grep -q ":<PORT> "; do sleep 0.5; done
```

Phòng ngừa: `start_aa.sh` dùng `exec uvicorn` (Mục 2.2) — PID bash bị thay bằng PID uvicorn, panel stop là tắt thật.

### 5.9 Tạo project bằng API: 5 điều kiện ngầm của `CreateProject`

Đọc `class_v2/projectModelV2/pythonModel.py::__check_args` trước khi tự động hoá. Bản 8.0.2:

1. `stype` chỉ nhận `uwsgi | gunicorn | command`. **Không có `wsgi`/`asgi`** → FastAPI bắt buộc `stype="command"` + `project_cmd="bash start_aa.sh"` (kèm `rfile`/`call_app` chỉ dùng cho uwsgi/gunicorn).
2. `python_bin` phải **tồn tại** và resolve được qua registry (5.10); bị chặn nếu nằm trong `/www/server/panel/pyenv`.
3. Hàm đọc `get.get("python_bin/s")`, nhưng `public.dict_obj` ném `ValueError: wrong field name` khi set key đó → phải tự dựng object lai dict/attribute (xem code mẫu 3.4 bước 4).
4. `_check_port` chạy **ngay lúc tạo** → port phải FREE trước khi gọi. Luôn stop service cũ + chờ port free.
5. `path` chỉ thuộc **một** project (`The Path [...] Already Exists Other Project`) — xem 5.11.

Cảnh báo `port not released in firewall, local access only` là bình thường khi không dùng firewall của panel.

### 5.10 Venv không được panel nhận: `Python Environment Not Found`

Panel **không quét** `.venv` trong project. Nguồn duy nhất là `/www/server/panel/data/python_project_env.json` (`EnvironmentManager.load_report()`); venv lạ phải `add_python_env()` (3.4 bước 1).

Bẫy: `find_venv_python()` làm `Path(path).resolve()` trước, rồi đi lên tìm `bin/python`:

- `.venv/bin/python -> python3 -> /usr/bin/python3` → resolve ra `/usr/bin/python3.10`, hàm đi tìm `/usr/bin/bin/python` → `Python environment does not exist`.
- Truyền **thư mục venv** `.../.venv` thì resolve giữ nguyên và nhận đúng.
- Hàm trả `None` khi **thành công** (không phải chuỗi lỗi) — đọc ngược kết quả là mất thời gian.
- File `data/python_project_name2env.txt` có thể không tồn tại ở 8.0.2; đừng phụ thuộc nó, hãy kiểm tra `python_project_env.json`.

### 5.11 Prep bất đồng bộ: vừa tạo chưa có `_cmd.sh`, `RemoveProject` bị chặn

`CreateProject` chỉ ghi row vào `sites` rồi `nohup py_project_env.py <id>`. Các sản phẩm đến **sau**: `vhost/scripts/<name>_cmd.sh`, `vhost/env/<name>.env`, thư mục log, và cả bước "try start".

- `prep/<name>.pid` còn sống = còn prep. Trong khoảng đó `RemoveProject` trả `Project Environment Installation in Progress` — **không phải** `database is locked`.
- Prep chết giữa đường để lại pid file stale → tự chặn lần tạo sau; xoá `prep/<name>.pid` rồi làm lại.
- Vì "1 path = 1 project", project **probe** dùng để test API sẽ chặn project thật trên cùng thư mục. Test xong phải `RemoveProject` (đúng `id` + `pjname`) trước khi tạo thật, hoặc probe ở thư mục khác.
- `simple_prep_env` chỉ cài requirements khi `requirement_path` được truyền; để `null` thì bỏ qua (tránh pip tự nâng cấp package của venv đang chạy production).

### 5.12 Bỏ Supervisor là đổi hành vi tự phục hồi, không phải bỏ luôn cơ chế

- Không còn supervisord: `auto_run=1` được `BTTask.project_daemon_service` (interval **120s**, `is_core`) quét và start lại. Thực đo: process chết → sống lại sau **~90s**. Đây là "downtime tối đa ~2 phút" phải nói trước với người vận hành.
- Daemon đếm lỗi ở `/www/server/panel/data/project_daemon_failures/<name>.pl`, `MAX_COUNT = 10` → quá 10 lần **bỏ luôn** project đó, không thử nữa (project "chết im lặng"). Khi debug nhớ xoá file này.
- `supervisord.service` có thể vẫn `enabled` với 0 program — vô hại; muốn dọn: `systemctl disable --now supervisord`.

### 5.13 Mô tả project nằm ở `sites.ps`

`CreateProject` gán `"ps": values["pjname"]` → mô tả mặc định trùng tên project. Sửa mô tả qua DB layer của panel, **không** cần tắt panel (khác với sửa schema/`project_config`):

```bash
cd /www/server/panel && ./pyenv/bin/python3 - <<'PY'
import sys
for p in ["/www/server/panel", "/www/server/panel/class", "/www/server/panel/class_v2"]:
    sys.path.insert(0, p)
import public
public.M('sites').where('name=?', ('api_360view',)).update({'ps': 'Mo ta ngan gon...'})
PY
```

`GetProjectList` trả port trong `project_config.port`, không phải field top-level — đừng đọc `row["port"]` rồi tưởng project thiếu port.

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
| PM2 (đúng user) | `PM2_HOME=<home> PATH=/www/server/nodejs/<ver>/bin:$PATH /www/server/nodejs/<ver>/bin/pm2 list` |
| List program Supervisor | `supervisorctl -c /etc/supervisor/supervisord.conf status` |
| Stop/Start 1 program Supervisor | `supervisorctl -c /etc/supervisor/supervisord.conf stop "<group>:*"` |
| Nạp lại ini Supervisor | `supervisorctl -c /etc/supervisor/supervisord.conf reread && ... update` |
| Đăng ký venv cho panel | `EnvironmentManager.add_python_env("venv", "<path>/.venv")` (trả `None` = OK) |
| Project đang prep? | `cat /www/server/python_project/prep/<project>.pid` → `kill -0 <pid>` |
| Đếm lỗi auto-run | `cat /www/server/panel/data/project_daemon_failures/<project>.pl` |
| Sửa mô tả project | `public.M('sites').where('name=?', (name,)).update({'ps': '...'})` |
