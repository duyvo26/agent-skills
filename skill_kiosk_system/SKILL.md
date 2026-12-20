---
name: kiosk-system
description: "Kiến trúc Kiosk Chuyên dụng (Debian/Ubuntu, GNOME Kiosk/cage, Wayland, Chromium Kiosk, Auto-login, Virtual Keyboard, Watchdog, Plymouth Boot Logo, quyền touchscreen, quyền mic Chrome). Actions: setup, configure, implement, review, fix, optimize. Keywords: kiosk, kiosk mode, gnome-kiosk, cage, wayland kiosk, chromium kiosk, virtual keyboard, auto-login, embedded linux, touchscreen kiosk, touchscreen permission denied, /dev/input, udev uaccess, chrome mic permission, getUserMedia, plymouth boot splash, silent boot, logo boot, thay logo ubuntu"
argument-hint: "[setup|configure|fix] [kiosk-system]"
metadata:
  author: duyvo26
  version: "1.2.0"
---

# Skill: Kiến trúc Kiosk Chuyên dụng (Dedicated Kiosk System)

## Mục tiêu

Thiết kế, cài đặt, cấu hình và vận hành hệ thống Kiosk chuyên dụng (Dedicated Kiosk Terminal / IoT Touchscreen Device / Máy công nghiệp) trên nền Linux (Debian 12/13, Ubuntu Server/Desktop). Đảm bảo giao diện web tự động mở toàn màn hình khi bật máy, chặn hoàn toàn Desktop thông thường, tự phục hồi khi crash và hỗ trợ màn hình cảm ứng mượt mà.

---

## 1. Kiến trúc Tổng quan

```
┌─────────────────────────────────────────────────────────────┐
│                   Phần cứng Kiosk                           │
│  (Màn hình cảm ứng Touchscreen, Camera, Serial, USB, Wifi)  │
└──────────────────────────────┬──────────────────────────────┘
                               │
┌──────────────────────────────▼──────────────────────────────┐
│                    Linux OS (Debian/Ubuntu)                 │
│         Kernel + Systemd + Udev + NetworkManager            │
└──────────────┬───────────────────────────────┬──────────────┘
               │                               │
┌──────────────▼─────────────┐   ┌─────────────▼──────────────┐
│ Backend Systemd Service    │   │ Wayland Display Manager    │
│ (Flask / FastAPI Backend)  │   │ GDM Auto-Login Session     │
│ Port 8000 / SQLite / Venv  │   │ (gnome-kiosk / Cage)       │
└──────────────┬─────────────┘   └─────────────┬──────────────┘
               │                               │
               │         HTTP Localhost        │
               └───────────────┬───────────────┘
                               │
                 ┌─────────────▼─────────────┐
                 │ Chromium Kiosk Fullscreen │
                 │ --kiosk --start-fullscreen│
                 │ --password-store=basic    │
                 │ --enable-virtual-keyboard │
                 └───────────────────────────┘
```

### Nguyên tắc khác biệt so với Desktop thông thường:
1. **Không nạp môi trường Desktop nặng nề**: Không GNOME Shell, không Dock, không thanh trạng thái (Top bar), không thông báo hệ thống làm che khuất giao diện vận hành.
2. **Khởi động một ứng dụng duy nhất**: Máy bật lên chỉ thấy ứng dụng web toàn màn hình (`--kiosk`).
3. **Tự phục hồi (Self-Healing)**: Backend chạy qua `systemd` tự khởi động lại nếu lỗi; Chromium chạy trong vòng lặp watchdog để tự bật lại nếu bị đóng.
4. **Trải nghiệm cảm ứng (Touch-First)**: Chống thao tác zoom/pinch ngoài ý muốn, chống vuốt lùi trang (overscroll navigation), tự bật bàn phím ảo khi chạm ô nhập liệu.

---

## 2. Cấu hình Tự động Đăng nhập (Auto-Login) & Session Kiosk

### 2.1 Cài đặt thành phần Kiosk Wayland

Trên Debian 12/13 hoặc Ubuntu:
```bash
sudo apt update
sudo apt install -y gnome-kiosk chromium python3-venv python3-pip
```

### 2.2 Cấu hình GDM3 Auto-Login

Tạo hoặc sửa `/etc/gdm3/daemon.conf`:
```ini
[daemon]
AutomaticLoginEnable=true
AutomaticLogin=pc
```
*(Thay `pc` bằng tên người dùng vận hành của máy).*

### 2.3 Chỉ định Session Kiosk cho User

Cập nhật file `/var/lib/AccountsService/users/<username>`:
```ini
[User]
Session=gnome-kiosk-script-wayland
XSession=gnome-kiosk-script-wayland
SystemAccount=false
```

Khi máy khởi động, GDM3 sẽ tự động đăng nhập user trực tiếp vào session `gnome-kiosk-script-wayland`, phiên này sẽ thực thi script tại `~/.local/bin/gnome-kiosk-script`.

---

## 3. Script Khởi chạy Kiosk Chuẩn (`start-kiosk.sh`)

Tạo file `~/.local/bin/gnome-kiosk-script` (hoặc đặt trong repo rồi symlink):

```bash
#!/usr/bin/env bash
set -e

# 1. Đợi backend khởi động và phản hồi sẵn sàng trước khi nạp trang
while ! curl -s http://127.0.0.1:8000/health >/dev/null && ! curl -s http://127.0.0.1:8000/ >/dev/null; do
  sleep 0.5
done

# 2. Xoá cờ crash cũ nếu có để Chromium không hiện popup khôi phục tab
USER_DATA_DIR="${HOME}/.config/chromium-kiosk"
if [ -f "${USER_DATA_DIR}/Default/Preferences" ]; then
  sed -i 's/"exit_type":"Crashed"/"exit_type":"Normal"/' "${USER_DATA_DIR}/Default/Preferences" 2>/dev/null || true
fi

# 3. Vòng lặp Watchdog: Nếu Chromium tắt hoặc bị tắt, tự mở lại ngay lập tức
while true; do
  chromium \
    --kiosk \
    --start-fullscreen \
    --no-first-run \
    --no-default-browser-check \
    --password-store=basic \
    --enable-virtual-keyboard \
    --disable-infobars \
    --disable-session-crashed-bubble \
    --disable-translate \
    --disable-features=Translate \
    --disable-pinch \
    --overscroll-history-navigation=0 \
    --autoplay-policy=no-user-gesture-required \
    --check-for-update-interval=31536000 \
    --user-data-dir="${USER_DATA_DIR}" \
    "http://127.0.0.1:8000"
  
  sleep 1
done
```

Cấp quyền thực thi:
```bash
chmod +x ~/.local/bin/gnome-kiosk-script
```

---

## 4. Bảng Flags Chromium "Sống Còn" Cho Kiosk

| Flag | Mục đích | Hậu quả nếu thiếu |
|---|---|---|
| `--kiosk` | Khóa trình duyệt ở chế độ Kiosk (ẩn URL bar, tabs, menu) | Người vận hành thấy thanh địa chỉ |
| `--start-fullscreen` | Chiếm toàn bộ độ phân giải màn hình | Xuất hiện viền cửa sổ |
| `--password-store=basic` | **CỰC KỲ QUAN TRỌNG**: Tắt lưu trữ khóa qua GNOME Keyring | **Hệ thống auto-login sẽ bị chặn bởi popup bắt nhập mật khẩu "Unlock Login Keyring"** |
| `--enable-virtual-keyboard` | Tự động kích hoạt bàn phím ảo cảm ứng khi chạm vào ô `<input>` | Không gõ được chữ/mật khẩu trên màn hình cảm ứng |
| `--disable-infobars` | Ẩn các thanh cảnh báo của trình duyệt | Hiện cảnh báo bảo mật hoặc extension |
| `--disable-session-crashed-bubble` | Tắt popup "Restore pages? Chromium didn't shut down correctly" | Người dùng thấy hộp thoại phiền phức khi máy bị ngắt điện đột ngột |
| `--disable-pinch` | Tắt cử chỉ chụm/zoom bằng nhiều ngón tay | Giao diện bị phóng to làm vỡ layout |
| `--overscroll-history-navigation=0` | Chặn vuốt mép màn hình để Back/Forward | Người dùng vô tình vuốt làm thoát trang |
| `--user-data-dir=...` | Tạo thư mục cấu hình riêng biệt | Tránh xung đột với trình duyệt cá nhân của hệ thống |

---

## 5. Dịch vụ Backend Systemd Chuẩn

Tạo file `/etc/systemd/system/<app-name>-backend.service`:

```ini
[Unit]
Description=May Phan Tich - Dedicated Backend Service
After=network.target

[Service]
Type=simple
User=pc
Group=pc
WorkingDirectory=/opt/may-phan-tich
Environment="PATH=/opt/may-phan-tich/.venv/bin:/usr/local/bin:/usr/bin:/bin"
Environment="PYTHONUNBUFFERED=1"
Environment="APP_TIMEZONE=Asia/Ho_Chi_Minh"
ExecStart=/opt/may-phan-tich/.venv/bin/python3 run.py
Restart=always
RestartSec=2
StandardOutput=journal
StandardError=journal

[Install]
WantedBy=multi-user.target
```

Kích hoạt và chạy dịch vụ:
```bash
sudo systemctl daemon-reload
sudo systemctl enable <app-name>-backend.service
sudo systemctl start <app-name>-backend.service
```

---

## 6. Phân Quyền Phần Cứng & Tắt Máy Không Cần Mật Khẩu

Kiosk thường cần kết nối Camera, Cổng Serial điều khiển động cơ, Ổ USB và lệnh tắt máy.

### 6.1 Gán nhóm ngoại vi cho user
```bash
sudo usermod -aG video,dialout,plugdev pc
```

### 6.2 Cấp quyền tắt máy qua Sudoers (NOPASSWD)
Tạo file `/etc/sudoers.d/pc-kiosk`:
```text
pc ALL=(ALL) NOPASSWD: /sbin/shutdown, /sbin/reboot, /usr/bin/nmcli
```
Cấp quyền file:
```bash
sudo chmod 0440 /etc/sudoers.d/pc-kiosk
```

---

---

## Quy tắc bắt buộc

1. **Luôn dùng `--password-store=basic`** cho Chromium khi chạy Auto-login để không bao giờ bị hỏi mật khẩu GNOME Keyring.
2. **Không chạy trình duyệt dưới quyền `root`** — chạy dưới user thường (`pc`), cấp quyền thiết bị qua Linux Groups (`video`, `dialout`).
3. **Phải kiểm tra backend sẵn sàng** (`while ! curl ...; do sleep 0.5; done`) trước khi mở Chromium để không bao giờ xuất hiện màn hình báo lỗi mạng `ERR_CONNECTION_REFUSED`.
4. **Chống vuốt điều hướng**: Bắt buộc có `--disable-pinch` và `--overscroll-history-navigation=0` cho mọi màn hình cảm ứng.
5. **Cấu hình múi giờ hệ thống chuẩn**: Luôn đặt `timedatectl set-timezone Asia/Ho_Chi_Minh` để đồng hồ và logs luôn chính xác theo giờ địa phương.

---

## Troubleshooting

| Triệu chứng | Nguyên nhân thường gặp | Cách xử lý |
|---|---|---|
| Khởi động bị kẹt hỏi mật khẩu "Unlock Keyring" | Auto-login không mở khóa GNOME Keyring | Thêm cờ `--password-store=basic` và xóa `~/.local/share/keyrings/*` |
| Máy vẫn hiện Desktop GNOME sau khi khởi động | GDM load session mặc định thay vì Kiosk | Sửa `/var/lib/AccountsService/users/<user>` đặt `Session=gnome-kiosk-script-wayland` |
| Bấm vào ô input không hiện bàn phím ảo | Thiếu cờ virtual keyboard | Thêm `--enable-virtual-keyboard` vào lệnh chạy Chromium |
| Tắt máy hoặc cúp điện đột ngột xong mở lên báo "Restore pages" | Cờ `exit_type` bị ghi là `Crashed` | Thêm lệnh `sed -i 's/"exit_type":"Crashed"/"exit_type":"Normal"/'` trong script khởi chạy |
| Camera không mở được (`Permission Denied`) | User chưa thuộc nhóm `video` | Chạy `sudo usermod -aG video <user>` |
| Chạm màn hình không ăn trong kiosk | User thiếu quyền `/dev/input/event*` | `usermod -aG input` + udev rule `TAG+="uaccess" GROUP="input" MODE="0660"` |
| Đã đủ quyền nhưng chạm vẫn không ăn |Cần phân biệt lỗi phần cứng vs tầng cage/Chrome | Bắt raw event: `sudo timeout 600 cat /dev/input/event0 > /home/<user>/ROBOT/touch-raw.log` (hoặc `libinput debug-events`), chạm thử: có event → lỗi cage/Chrome; 0 dòng → thử reset USB port (`echo 0 > /sys/bus/usb/devices/<port>/authorized; sleep 1; echo 1 > ...`), reboot; vẫn 0 dòng → nghi cáp/controller/panel, không phải driver |
| Chrome kiosk không hiện popup xin quyền mic | Bật `--use-fake-ui-for-media-stream` hoặc quyền đã bị chặn theo origin khác | Bỏ cờ fake-ui; cấp quyền đúng origin đang dùng (localhost vs 127.0.0.1) |
| Boot vẫn hiện logo Ubuntu dù đã tạo theme | `default.plymouth`/plymouthd.conf còn trỏ theme cũ | `update-alternatives --set default.plymouth ...` + `update-initramfs -u` |

---

---

## 7. Plymouth Boot Splash — Hiển thị Logo Khi Khởi Động

Thay thế hoàn toàn màn hình dòng lệnh (boot text) bằng logo công ty trong suốt quá trình khởi động.

### 7.1 Điều kiện tiên quyết

```bash
# Kiểm tra Plymouth đã cài chưa
plymouth --version

# Kiểm tra module script.so (bắt buộc để dùng theme tùy chỉnh)
ls /usr/lib/x86_64-linux-gnu/plymouth/script.so

# Cài nếu thiếu
apt install -y plymouth plymouth-themes
```

### 7.2 Chuẩn bị file Logo

| File | Kích thước | Mục đích |
|------|-----------|---------|
| `logo.png` | Gốc (bất kỳ) | Nguồn gốc |
| `logo-plymouth.png` | 900×600px | Dùng cho Plymouth theme |
| `logo-icon.png` | 600×600px (crop) | Favicon + Topbar web app |
| `boot-wallpaper.png` | 1920×1080px | GNOME Desktop wallpaper |

Tạo các biến thể bằng ImageMagick:
```bash
# Scale logo cho Plymouth (giữ tỷ lệ, nền đen)
convert logo.png -resize 900x600 -background black -gravity center -extent 900x600 logo-plymouth.png

# Crop icon vuông từ logo (điều chỉnh vùng crop tùy logo)
convert logo.png -crop 600x600+<x>+<y> logo-icon.png

# Tạo boot wallpaper 1920×1080 nền đen với logo căn giữa
convert -size 1920x1080 xc:black \
  \( logo-plymouth.png -resize 900x600 \) \
  -gravity center -composite boot-wallpaper.png
```

### 7.3 Tạo Plymouth Theme tùy chỉnh

```bash
mkdir -p /usr/share/plymouth/themes/kiosk-brand
cp logo-plymouth.png /usr/share/plymouth/themes/kiosk-brand/logo.png
```

Tạo file `/usr/share/plymouth/themes/kiosk-brand/kiosk-brand.plymouth`:
```ini
[Plymouth Theme]
Name=Color Energy Analyzer Boot Splash
Description=Boot Splash Theme for Color Energy Analyzer
ModuleName=script

[script]
ImageDir=/usr/share/plymouth/themes/kiosk-brand
ScriptFile=/usr/share/plymouth/themes/kiosk-brand/kiosk-brand.script
```

Tạo file `/usr/share/plymouth/themes/kiosk-brand/kiosk-brand.script`:
```javascript
# Nền đen tuyền
Window.SetBackgroundTopColor(0.0, 0.0, 0.0);
Window.SetBackgroundBottomColor(0.0, 0.0, 0.0);

# Nạp và scale logo vừa màn hình (tối đa 55% chiều rộng, tối đa 900px)
logo.raw = Image("logo.png");

screen_w = Window.GetWidth();
screen_h = Window.GetHeight();

target_w = screen_w * 0.55;
if (target_w > 900) target_w = 900;
if (target_w < 320) target_w = 320;

scale    = target_w / logo.raw.GetWidth();
target_h = logo.raw.GetHeight() * scale;

logo.image  = logo.raw.Scale(target_w, target_h);
logo.sprite = Sprite(logo.image);

# Căn giữa màn hình
logo.x = Window.GetX() + (screen_w - target_w) / 2;
logo.y = Window.GetY() + (screen_h - target_h) / 2;

logo.sprite.SetPosition(logo.x, logo.y, 10);
logo.sprite.SetOpacity(1.0);

fun refresh_callback() { }
Plymouth.SetRefreshFunction(refresh_callback);
```

### 7.4 Kích hoạt Theme và Rebuild Initramfs

```bash
# Đặt theme mặc định VÀ tự động rebuild initramfs (cần ~30–60 giây)
plymouth-set-default-theme -R kiosk-brand

# Xác nhận theme đang active
plymouth-set-default-theme
# → kiosk-brand

# Xác nhận theme + logo đã vào initramfs
lsinitramfs /boot/initrd.img-$(uname -r) | grep -i kiosk
# → usr/share/plymouth/themes/kiosk-brand/...
```

### 7.5 Cấu hình GRUB — Silent Boot (ẩn hoàn toàn dòng lệnh)

Sửa `/etc/default/grub`:
```bash
GRUB_TIMEOUT=0
GRUB_TIMEOUT_STYLE=hidden
GRUB_CMDLINE_LINUX_DEFAULT="quiet splash loglevel=0 vt.global_cursor_default=0 rd.systemd.show_status=false udev.log_priority=3"
```

> [!IMPORTANT]
> **Bắt buộc phải có từ khóa `splash`** trong `GRUB_CMDLINE_LINUX_DEFAULT`.  
> Nếu chỉ có `quiet` mà thiếu `splash`, Plymouth **không được kích hoạt** — máy vẫn hiện dòng lệnh.

Áp dụng:
```bash
update-grub
```

### 7.6 Đặt GNOME Wallpaper (Desktop sau khi boot)

```bash
# Chạy dưới user kiosk (cần XDG_RUNTIME_DIR)
XDG_RUNTIME_DIR=/run/user/$(id -u pc) \
  su - pc -c "DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$(id -u pc)/bus \
  gsettings set org.gnome.desktop.background picture-uri \
  'file:///opt/may-phan-tich/app/static/img/boot-wallpaper.png'"
```

### 7.7 Kiểm tra

```bash
# Kiểm tra GRUB đã ghi splash chưa
grep 'splash' /boot/grub/grub.cfg | head -3

# Kiểm tra theme active
cat /etc/plymouth/plymouthd.conf

# Test nhanh Plymouth (không cần reboot) - chạy từ TTY, không phải SSH
plymouthd --no-daemon & sleep 1 && plymouth show-splash && sleep 5 && plymouth quit
```

### 7.8 Troubleshooting Plymouth

| Triệu chứng | Nguyên nhân | Cách xử lý |
|------------|------------|-----------|
| Vẫn thấy dòng lệnh, không thấy logo | Thiếu `splash` trong GRUB | Thêm `splash` vào `GRUB_CMDLINE_LINUX_DEFAULT` rồi `update-grub` |
| Plymouth chạy nhưng màn hình đen (không hiện logo) | `script.so` không có trong initramfs | Chạy lại `plymouth-set-default-theme -R kiosk-brand` |
| Logo bị vỡ/méo | Kích thước `logo.png` trong theme không đúng | Kiểm tra `logo.raw.GetWidth()` ≠ 0; scale lại ảnh |
| Plymouth hiện nhưng tắt sớm, sau đó lại hiện text | `systemd` override Plymouth | Thêm `rd.systemd.show_status=false` vào GRUB |
| Màn hình nháy khi chuyển sang Wayland | KMS chưa khởi động kịp | Thêm `i915.modeset=1` (Intel) hoặc `amdgpu.modeset=1` (AMD) vào GRUB |

---

## 8. Kiosk Cage + Chrome — bài học thực chiến (robot kiosk, 2026-12)

### 8.1 Session `cage` thay GNOME Shell
Không cần desktop: dùng session Wayland tối giản `cage`, chạy script watchdog mở Chrome kiosk.

`/usr/share/wayland-sessions/<ten>-kiosk-wayland.desktop`:
```ini
[Desktop Entry]
Name=Robot kiosk
Comment=Kiosk session (no desktop)
Exec=cage -d -- /home/<user>/.local/bin/gnome-kiosk-script
Type=Application
```
- `/var/lib/AccountsService/users/<user>`: `Session=` và `XSession=` cùng trỏ session trên.
- Backend nên là **systemd system service** (`User=<user>`, `Restart=always`), không phải user service, để chạy trước khi Chrome mở.
- Đổi session cần `systemctl restart accounts-daemon gdm`; đổi lại desktop tạm thời thì đặt `Session=ubuntu` rồi restart 2 service đó.
- Xoá hết autostart kiểu `~/.config/autostart/*.desktop` và user service cũ, nếu không Chrome sẽ mở 2 lần.

### 8.2 Quyền thiết bị cảm ứng (lỗi hay gặp nhất)
Triệu chứng trong log `cage`/`libinput`: `Failed to open /dev/input/eventX (Permission denied)` → chạm không ăn.

`/etc/udev/rules.d/70-kiosk-input.rules`:
```text
SUBSYSTEM=="input", KERNEL=="event*", TAG+="uaccess", GROUP="input", MODE="0660"
```
```bash
sudo usermod -aG input <user>
sudo udevadm control --reload-rules && sudo udevadm trigger
getfacl /dev/input/event0        # phải thấy user:<user>:rw-
libinput list-devices | grep -A3 -i touch
```
Nhớ đưa file rules vào script cài đặt (`deploy/cai_dat_kiosk.sh`) để lần sau tự áp dụng.

### 8.3 Quyền mic/camera của Chrome trong kiosk
- Quyền cấp **theo origin**: `http://localhost:8000` và `http://127.0.0.1:8000` là 2 origin khác nhau. Cấp cho cái nào thì URL kiosk phải dùng đúng cái đó.
- Muốn Chrome hiện popup cấp quyền thật: **bỏ** `--use-fake-ui-for-media-stream` và bỏ policy auto-allow; thêm nút trong trang cài đặt gọi `getUserMedia({audio:true})` để bật popup.
- Cách cấp khi kiosk đang chạy: tạm chuyển session về desktop, mở Chrome với **cùng** `--user-data-dir` của kiosk, cấp quyền, rồi đổi session lại kiosk.
- **Không mở được `chrome://settings/content/microphone` từ trang web/backend**: Chromium chặn nội dung web điều hướng sang `chrome://` (xem như URL lạ → rơi về trang Google). Muốn mở đúng trang settings phải làm thủ công trên desktop với **cùng** `--user-data-dir` của kiosk (xem bullet trên). Có thể để nút `POST /mo-cai-dat-mic` như tiện ích nhưng phải có đường lùi desktop.
- Kiểm tra quyền đã lưu: `~/.config/chrome-kiosk/Default/Preferences` (mục `profile.content_settings.exceptions.media_stream_mic`, `setting: 1` = allow, `2` = block).

### 8.4 Plymouth: đã cài theme riêng mà vẫn hiện logo Ubuntu
`plymouth-set-default-theme -R <theme>` chưa đủ nếu alternatives còn trỏ theme cũ:
```bash
plymouth-set-default-theme <theme>
cat /etc/plymouth/plymouthd.conf            # Theme=<theme>
ls -l /etc/alternatives/default.plymouth    # phải trỏ theme của mình
update-alternatives --set default.plymouth /usr/share/plymouth/themes/<theme>/<theme>.plymouth
lsinitramfs /boot/initrd.img-$(uname -r) | grep <theme>
update-initramfs -u
```
- `cmdline.txt`/`GRUB_CMDLINE_LINUX_DEFAULT` phải có `splash`; `disable_splash=1` (config.txt) chỉ tắt rainbow của firmware, giữ nguyên.

### 8.5 Cập nhật Chrome cho kiosk
Kiosk hay bị kẹt bản Chrome cũ (vd 155). Cập nhật qua apt repo Google rồi restart session kiosk (`systemctl restart gdm`), không cần reboot máy. Kiểm tra `google-chrome --version` và mở lại trang chính.

---

---

## File liên quan

- [Cấu trúc Dự án Tiêu chuẩn](skill: project-structure)
- [Quản lý Mạng Wi-Fi](skill: wifi-management)
- [Logging & Monitoring Chuẩn](skill: logging-monitoring)