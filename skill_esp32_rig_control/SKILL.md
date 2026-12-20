---
name: esp32-rig-control
description: "Kết nối & điều khiển ESP32 OpenPano panorama rig (BLE GATT v2, servo T 180° positional + servo B 360° continuous): nạp firmware bằng arduino-cli, flash speed 115200, giao thức #seq CMD, B_START/B_STOP closed-loop bằng ARKit yaw, test servo, debug log. Actions: setup, flash, connect, control, test, fix. Keywords: esp32, esp32_pano, esp32 rig, arduino-cli, flash esp32, servo T, servo B, B_START, B_STOP, Move_T, HOME_T, OpenPano rig, panorama rig, ESP32_PANO, BLE rig, chẩn đoán rig"
argument-hint: "[setup|flash|connect|control|test|fix] [port]"
metadata:
  author: duyvo26
  version: "1.0.0"
---

# Skill: Kết nối & điều khiển ESP32 OpenPano Rig

## Khi nào dùng
- Cần nạp firmware ESP32 bằng Mac/Windows (arduino-cli / Arduino IDE).
- App iOS cần điều khiển rig xoay panorama: servo T (180°) và servo B (360°).
- Auto capture lỗi timeout, không xoay, không chụp, B không dừng.
- Cần hiểu protocol BLE v2 giữa app và ESP32.

## Phần cứng & vai trò servo
| Servo | GPIO | Loại | Cách xác định góc |
|-------|------|------|-------------------|
| T (tilt) | 13 | 180° positional | Firmware biết góc (0–180, 90 = ngang); app verify bằng ARKit pitch |
| B (pan) | 12 | 360° continuous | Không có feedback; app đo ARKit yaw và bật/tắt B_START/B_STOP closed-loop |

Pins khác: OLED SDA 21 / SCL 22, buzzer 4, nút HOME 32 (INPUT_PULLUP).

## Protocol BLE v2 (seq-id)
Firmware: `firmware/esp32_pano/` (OpenPano repo) — BLE name `ESP32_PANO`.
- Service UUID: `2f5a8c10-7c1e-4a2b-9d3f-5b6c7d8e9f01`
- Characteristic: `2f5a8c10-7c1e-4a2b-9d3f-5b6c7d8e9f02` (Write + Notify)

Frame (không cần newline):
```
App -> ESP32:  #<seq> <CMD> [args]
ESP32 -> App:  #<seq> OK [data]      hoặc   #<seq> ERR <reason>
```
Chỉ 1 request in-flight; timeout rõ ràng; response không khớp seq bị bỏ qua.

Lệnh:
- `PING` -> `OK`
- `STATUS` -> `OK T=<0..180> B=<0|1>`
- `HOME_T` -> `OK` khi T tới 90°
- `MOVE_T <deg>` -> `OK` khi tới; `ERR busy` nếu T đang chạy
- `B_START <dir> [mag]` (dir ±1, mag 3–20, default 10) -> `OK` ngay
- `B_STOP` / `STOP` -> `OK`
- `BEEP` -> `OK`

Quy tắc:
- Firmware tự dừng B khi client disconnect hoặc sau 30s (safety).
- B quay tự do nên không dùng `RESET_B` hay `MOVE_B|góc` kiểu dead-reckoning; không cần HOME giữa chừng.
- Auto flow: `HOME_T` → `MOVE_T` + verify ARKit pitch → yaw closed-loop (`B_START`/`B_STOP`, poll 60ms, dự đoán braking 120ms, tự học chiều quay ở lần đầu, 4 vòng tinh chỉnh ±3°) → capture.

## Cài arduino-cli + ESP32 core (macOS)
```bash
# tải arduino-cli arm64 vào ~/.local/bin
mkdir -p ~/.local/bin
curl -sL -o /tmp/cli.tar.gz https://github.com/arduino/arduino-cli/releases/download/v1.6.1/arduino-cli_1.6.1_macOS_ARM64.tar.gz
cd /tmp && tar xzf cli.tar.gz && cp arduino-cli ~/.local/bin/ && chmod +x ~/.local/bin/arduino-cli

export PATH="$HOME/.local/bin:$PATH"
arduino-cli config add board_manager.additional_urls https://espressif.github.io/arduino-esp32/package_esp32_index.json
arduino-cli core update-index
arduino-cli core install esp32:esp32          # v4.x, ~600MB
arduino-cli lib install "ESP32Servo" "Adafruit GFX Library" "Adafruit SSD1306"
```

## Compile + Flash
```bash
# liệt kê port (ESP32 thường /dev/cu.usbserial-*)
arduino-cli board list

# QUAN TRỌNG: dùng UploadSpeed=115200
arduino-cli compile --fqbn esp32:esp32:esp32 firmware/esp32_pano
arduino-cli upload  --fqbn 'esp32:esp32:esp32:UploadSpeed=115200' \
  -p /dev/cu.usbserial-110 firmware/esp32_pano
```
- 921600 hay lỗi `Unable to verify flash chip connection / No more data` → hạ 115200 là được.
- Script có sẵn: `firmware/esp32_pano/flash_mac.sh /dev/cu.usbserial-XXXX`; Windows: `flash.bat` (sửa COM3).

## Kiến trúc firmware (`firmware/esp32_pano/`)
- `esp32_pano.ino`: BLE GATT server (core ESP32 4.0 API `BLE.h`: `BLE.begin`, `createServer`, `createService`, `createCharacteristic`, `onWrite`, `setValue` + `notify`, `BLEAdvertising`, restart advertising khi disconnect).
- `motors.ino`: T state machine 10ms/deg + settle 50ms; B `startB(dir, mag)`/`stopB()` + auto-stop 30s.
- `display.ino`: SSD1306 128x64.
- `config.h`: pins, UUID, servo limits/PWM.
- Không dùng WiFi AP/TCP nữa (đã bỏ để iPhone giữ internet).

## App iOS liên quan
- `ESP32RigController.swift`: CoreBluetooth central, delegate `nonisolated` → `Task { @MainActor ... }`; scan theo service UUID, chờ `isNotifying` mới coi là connected; `request()` gửi `#seq` + chờ notify khớp seq; timeout waiter theo id; log `Documents/rig_log.txt`.
- `AutoCaptureRunner.swift`: sequence auto + ARKit feedback.
- `AutoRigView.swift`: tab Auto move + log TX/RX.
- `RigTestView.swift`: test PING/STATUS/HOME_T/MOVE_T/B_START±/B_STOP/raw.
- `Info.plist`: cần `NSBluetoothAlwaysUsageDescription`.

## Troubleshooting
| Triệu chứng | Nguyên nhân | Cách xử lý |
|---|---|---|
| Upload lỗi stub/flash chip | speed 921600 không ổn định | `UploadSpeed=115200` |
| Scan không thấy `ESP32_PANO` | firmware cũ WiFi / chưa flash v2 / Bluetooth tắt | Flash firmware v2, bật Bluetooth, cấp quyền |
| Kẹt "Đang tìm ESP32_PANO" | quyền Bluetooth chưa cấp / advertised service sai UUID | Kiểm tra Settings Privacy Bluetooth; UUID khớp `config.h` |
| Lệnh timeout | response không khớp seq / quên subscribe notify | Đảm bảo gọi `setNotifyValue(true)` và đợi `isNotifying` |
| T về home nhưng app báo lỗi | firmware cũ không trả đúng seq / app parse sai | Dùng firmware v2 (`#seq OK`) |
| B quay mãi không dừng | client mất kết nối giữa chừng | Firmware auto-stop 30s; app `cancel()` gửi `B_STOP` |
| Auto lệch góc | ARKit yaw trôi/chậm, braking time | Tăng/giảm `0.12s` braking, tolerance 3°, tăng vòng tinh chỉnh |
| Cần xem log app | — | `xcrun devicectl device copy from --device <UDID> --domain-type appDataContainer --domain-identifier com.duyvo26.openpano --source Documents/rig_log.txt --destination _tmp/rig_log.txt` |

## Checklist test nhanh
1. Flash firmware v2 → serial/OLED báo `BLE ready: ESP32_PANO`.
2. App → Settings → Kết nối Bluetooth → Kết nối (cấp quyền Bluetooth).
3. Settings → Test Rig: PING → STATUS → MOVE_T → B_START +1 → B_STOP → HOME_T.
4. Capture → tab Auto move → Bắt đầu auto capture.
