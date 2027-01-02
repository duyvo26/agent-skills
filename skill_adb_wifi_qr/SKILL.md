---
name: adb-wifi-qr
description: "Tạo mã QR và kết nối ADB Wi-Fi tới máy Android (Android 11+ Wireless debugging) tự động: sinh QR chuẩn WIFI:T:ADB;S:studio-...;P:...;;, show ảnh QR trực tiếp trong OpenCode (browser file preview, KHÔNG mở Preview/app ngoài), chạy watcher mDNS tự adb pair + adb connect. Actions: create QR, pair, connect, show image, troubleshoot. Keywords: adb wifi, wireless debugging, QR pairing, quét QR kết nối, adb pair, adb connect, mdns, studio- QR, Android ADB over WiFi, show QR in OpenCode"
argument-hint: "[create-qr|pair|connect|show|troubleshoot]"
metadata:
  author: duyvo26
  version: "1.0.0"
---

# Skill: ADB Wi-Fi QR Pairing — Tạo QR & kết nối ADB Android tự động

## Mục tiêu

Kết nối ADB Wi-Fi tới máy Android (Android 11+, Xiaomi/HyperOS "quét QR kết nối") bằng cách:
1. Sinh QR chuẩn `WIFI:T:ADB;S:<service>;P:<password>;;` với service `studio-...` như Android Studio.
2. Show ảnh QR trực tiếp trong OpenCode — luôn dùng `tools.browser.tabs.open({ path })`, KHÔNG chạy `open -a Preview` hay app ngoài.
3. Chạy watcher ngầm: theo dõi `adb mdns services` → `adb pair` → `adb connect`/`adb devices`.

## Khi nào dùng

- Người dùng nói "tạo mã QR kết nối ADB", "máy có mục quét QR kết nối", "pair ADB wifi bằng QR", "show QR".
- Cần nối máy Android không cắm cáp USB.

## Công cụ

Script trong skill: `scripts/gen_adb_qr.py` và `scripts/qr_pair_watcher.py` (thay `<skill_dir>` bằng đường dẫn thư mục skill, ví dụ `~/.config/opencode/skills/adb-wifi-qr` hoặc `~/.gemini/config/skills/adb-wifi-qr`).

ADB mặc định: `~/Library/Android/sdk/platform-tools/adb` (macOS). Python cần package `qrcode` + Pillow.

### Quy trình chuẩn

1. **Sinh QR + metadata** (ghi vào `<project>/_tmp/`):

```bash
cd <project_root>
python3 <skill_dir>/scripts/gen_adb_qr.py --out-dir _tmp
# -> _tmp/adb_qr_pairing.png, _tmp/adb_qr_pairing.json
# payload dạng: WIFI:T:ADB;S:studio-XXXXXXXXXX;P:XXXXXXXXXXXX;;
```

2. **Show ảnh QR ngay trong OpenCode** (bắt buộc show ở agent/code view):

```js
// Execute / Code Mode — KHÔNG dùng `open -a Preview`
const r = await tools.browser.tabs.open({
  path: "<absolute_path>/<project>/_tmp/adb_qr_pairing.png",
});
// -> { path: "...", shown: "file" } : ảnh render trong file preview của OpenCode
```

Nếu cần ảnh hiện trong tab HTML lớn hơn: tạo file HTML `<img src="adb_qr_pairing.png">` cùng thư mục `_tmp/` rồi mở `browser.tabs.open({ path: htmlPath })`; không mở app ngoài.

3. **Chạy watcher ngầm** (background shell; timeout ~240s):

```bash
cd <project_root>
python3 -u <skill_dir>/scripts/qr_pair_watcher.py > _tmp/qr_pair.log 2>&1
```

4. **Người dùng quét QR trên máy**: mở Developer options → Wireless debugging → quét QR kết nối. Watcher sẽ tự:
   - thấy service `studio-... _adb-tls-pairing._tcp <ip>:<port>` trong `adb mdns services`,
   - chạy `adb pair <ip>:<port> <password>` → `Successfully paired to ... [guid=adb-...]`,
   - chờ `_adb-tls-connect._tcp`, `adb connect <ip>:<port>` nếu cần,
   - ghi `Final devices` vào `_tmp/qr_pair.log`.

5. **Kiểm tra & dọn**:

```bash
tail -30 _tmp/qr_pair.log
adb devices -l
```

- Xác nhận device `device` + model; dừng watcher nếu còn chạy (`pkill -f qr_pair_watcher.py`).
- Không commit `_tmp/` (đã gitignore); QR hết hạn sau khi pair — mỗi lần cần QR mới.
- Tuân thủ `build-hygiene`: sau khi xong không để watcher/python chạy nền.

## Định dạng QR (từ Android Studio)

```
WIFI:T:ADB;S:<service>;P:<password>;;
```

- service: `studio-` + 10 ký tự `[a-zA-Z0-9-]`.
- password: 12 ký tự; studio cho phép `a-zA-Z0-9!@#$%^&*()-+*/<>{}` nhưng script chọn alnum để tránh ký tự đặc biệt WiFi/QR (`;,:"\\`).
- Android sẽ advertise mDNS `_adb-tls-pairing._tcp` với instance name = service; máy tính gọi `adb pair` bằng password trong QR.

## Cách khác (pairing code 6 số)

```bash
adb pair <IP>:<PORT> <6-digit-code>
adb devices -l
```

hoặc `adb connect <IP>:<PORT>` nếu đã pair trước.

## Troubleshooting

| Hiện tượng | Xử lý |
|---|---|
| `adb mdns services` trống / không thấy pairing service | Kiểm tra Mac và máy cùng mạng Wi-Fi, bật Wireless debugging; `adb kill-server && adb start-server`; kiểm tra firewall |
| Watcher log `NO PAIRING SERVICE FOUND` | QR hết hạn/không đúng service — sinh QR mới, quét lại |
| Pair xong nhưng chưa có device | Tìm `_adb-tls-connect._tcp` trong `adb mdns services` rồi `adb connect <ip:port>`; hoặc cắm cáp xem serial |
| Máy Xiaomi lỗi cài đặt | Xác nhận hộp thoại "Cài đặt qua USB" trên máy — lỗi `INSTALL_FAILED_USER_RESTRICTED` |
