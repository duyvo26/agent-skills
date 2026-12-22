---
name: esp32-mobile-link
description: "Hướng dẫn chọn công nghệ và code kết nối ESP32 với điện thoại cho cả hai phía: firmware ESP32 (Arduino-ESP32 core 4.x BLE.h, NimBLE/ESP-IDF, arduino-cli) và app mobile (iOS SwiftUI CoreBluetooth Swift 6, Android Kotlin BluetoothGatt, Flutter/React Native). Gồm thiết kế protocol seq-id #<seq> CMD -> OK/ERR, notify/write, timeout, auto-reconnect, loading UX, failsafe, sụt áp servo, test với nRF Connect + log. Actions: setup, choose, implement, connect, debug, fix, optimize. Keywords: esp32 phone, esp32 mobile, esp32 ios, esp32 android, esp32 flutter, ble gatt, corebluetooth, bluetoothgatt, arduino-esp32, esp32 firmware, wifi softap, websocket, mqtt, iot, điều khiển esp32 bằng điện thoại, kết nối esp32 điện thoại, protocol seq-id, BLE reconnect, ESP32_PANO"
argument-hint: "[choose|firmware|ios|android|flutter|protocol|debug]"
metadata:
  author: duyvo26
  version: "1.0.0"
---

# Skill: Kết nối ESP32 ↔ điện thoại (ESP32 firmware + Mobile app)

## Khi nào dùng
- Bắt đầu dự án mới: điện thoại điều khiển / đọc dữ liệu từ ESP32 (robot, rig, cảm biến, đèn, kiosk).
- Cần chọn transport: BLE, Wi-Fi SoftAP, Wi-Fi LAN/WebSocket, MQTT.
- Cần code cả 2 phía: firmware ESP32 và app iOS / Android / Flutter / React Native.
- Debug: không scan thấy, connect được nhưng timeout, mất kết nối giữa chừng, motor chạy mãi khi app đóng, app treo khi kết nối.

Liên quan (load khi cần chi tiết OpenPano):
- `skill: ble-connection` — CoreBluetooth ↔ ESP32 `BLE.h` GATT server theo protocol seq-id (bản đầy đủ).
- `skill: esp32-rig-control` — firmware OpenPano rig, flash arduino-cli, servo T/B, auto capture.

## 1. Chọn công nghệ kết nối

| Công nghệ | Dùng khi | Băng thông / độ trễ | Ưu | Nhược |
|---|---|---|---|---|
| **BLE GATT** (khuyến nghị cho điều khiển) | Lệnh điều khiển ngắn, trạng thái, cảm biến vài chục byte, cần iPhone vẫn có internet | ~20 byte/notify mặc định (MTU 23), đàm phán MTU 185–512; thực tế vài chục KB/s; 20–60ms | Không chiếm Wi-Fi, tiết kiệm pin, iOS/Android hỗ trợ chuẩn, không cần router | Băng thông thấp, phức tạp state machine, giới hạn payload/MTU, app nền dễ đứt |
| **Wi-Fi SoftAP + TCP/HTTP/WebSocket** | Truyền ảnh/video/log lớn, OTA, cấu hình Wi-Fi cho ESP32 | LAN 1–10 MB/s, vài ms | Nhanh, dễ debug bằng trình duyệt | iPhone phải tự vào Wi-Fi của ESP32 (iOS không cho app tự join), dễ mất internet/cellular, tốn pin, IP cố định 192.168.4.1 |
| **Wi-Fi LAN + HTTP/WebSocket/MQTT** | Cần dữ liệu lớn / nhiều client / cloud, cả hai cùng router | Cao, ổn định | Nhiều client, debug dễ, OTA tốt | Phụ thuộc router/IP/mDNS, cần `NSLocalNetworkUsageDescription`, bảo mật phải tự làm |
| **USB Serial** | Nạp firmware, debug trên bàn | Rất nhanh | Đơn giản | Chỉ dev, không dùng cho sản phẩm cầm tay |
| **Classic Bluetooth SPP** | — | — | — | **iOS không hỗ trợ** → không chọn |
| **ESP-NOW** | ESP32 ↔ ESP32 | Nhanh, tiết kiệm | Không cần router | Điện thoại không nói ESP-NOW trực tiếp |

**Khuyến nghị mặc định:** **BLE GATT cho lệnh điều khiển** (đơn giản, giữ internet trên iPhone). Khi cần băng thông lớn: **hybrid** — BLE để điều khiển/đưa credential, Wi-Fi (STA vào router hoặc SoftAP) để truyền dữ liệu/OTA. Không dùng Wi-Fi SoftAP làm kênh điều khiển chính nếu app cần internet (bản đồ, cloud, AI...).

## 2. Kiến trúc chuẩn (BLE)

```
ESP32 (GATT server)                          Điện thoại (central)
─────────────────────                        ─────────────────────
BLE advertising: tên + service UUID   ←→     Scan theo service UUID → connect
Control characteristic (Write|Notify)  ←→     Discover → setNotifyValue(true)
  onWrite: copy lệnh vào buffer               Chỉ coi là CONNECTED khi notify đã bật
  loop(): xử lý lệnh, trả #seq OK/ERR         request(): gửi #seq, chờ đúng #seq, timeout
State machine không block (servo/sensor)      State machine UI (connecting/connected/error)
Failsafe: stop output khi disconnect          Auto-reconnect + resync STATUS
```

Nguyên tắc bắt buộc:
1. Một request in-flight tại một thời điểm; mọi response khớp theo `seq`.
2. Firmware **advertise lại** trong `onDisconnect`; app giữ `CBPeripheral` để reconnect trực tiếp, không quét lại từ đầu.
3. Firmware dừng mọi actuator trong `onDisconnect` + có timeout an toàn (watchdog phần mềm/cứng).
4. App chỉ chuyển sang trạng thái connected khi **characteristic notify đã subscribe xong** (`isNotifying == true`), không phải ngay khi BLE link connected.
5. Sau reconnect: app gửi `STATUS`/`HELLO` để đồng bộ trạng thái thật của thiết bị trước khi tiếp tục.
6. Callback BLE (`onWrite`, delegate) không được block: chỉ copy dữ liệu vào buffer, xử lý trong `loop()`/task riêng.

Characteristic nên thiết kế:
- `control` (`Write | Notify`): request/response dạng text (dễ debug).
- `telemetry` (`Notify` only, tuỳ chọn): dữ liệu định kỳ (không trộn với response).
- `bulk` (`WriteWithoutResponse`/`Notify`, tuỳ chọn): ảnh/log/OTA khi chấp nhận BLE chậm.
- iOS tự ghi CCCD khi `setNotifyValue(true)`; **Android phải tự ghi descriptor 0x2902**.

## 3. Thiết kế protocol text seq-id

Frame (không cần newline trên BLE vì mỗi write là một message; trên TCP/WebSocket thì dùng newline):
```
App   -> ESP32:  #<seq> <CMD> [args...]
ESP32 -> App   :  #<seq> OK [data...]     hoặc   #<seq> ERR <reason>
```
- `seq` tăng dần mỗi request; mỗi response chỉ chấp nhận khi đúng prefix `#<seq> `.
- 1 request in-flight; timeout: 3s cho lệnh nhanh (`PING`, `STATUS`), 6–10s cho lệnh cơ khí/calibration.
- Giới hạn dòng `<= 64` ký tự (BLE MTU mặc định chỉ 20 byte notify).
- Lệnh nên idempotent; lệnh dài trả lời sau khi xong (hoặc `OK ACCEPTED` rồi tự `EVENT ...`).
- Lỗi chuẩn hoá: `ERR busy`, `ERR unknown`, `ERR bad_args`, `ERR range`.

Ví dụ bộ lệnh điều khiển thiết bị:
| Lệnh | Phản hồi | Ghi chú |
|---|---|---|
| `PING` | `OK` | kiểm tra sống |
| `HELLO` / `CAPS` | `OK v=2 fw=...` | đàm phán phiên bản, capability |
| `STATUS` | `OK T=90 B=0` | gọi sau reconnect để resync |
| `MOVE_T <deg>` | `OK` khi xong (async) | `ERR busy` nếu đang chạy |
| `B_PULSE <±ms> [mag]` | `OK` khi tự dừng | lệnh chuyển động có thời hạn |
| `B_STOP` | `OK` | dừng khẩn cấp, idempotent |
| `BEEP` | `OK` | phản hồi tại thiết bị |

Dữ liệu > MTU: hoặc đàm phán MTU, hoặc chunk `CHUNK <i>/<n> <data>`; với luồng nhị phân lớn (audio/ảnh) nên chuyển sang Wi-Fi hoặc định dạng binary header `[type][seq][len][payload][crc16]`.

## 4. Firmware ESP32

### 4.1 Toolchain
```bash
# Arduino CLI (đã cài esp32 core)
arduino-cli compile --fqbn esp32:esp32:esp32 firmware/esp32_pano
# UploadSpeed 921600 fail trên USB-UART clone → hạ 115200
arduino-cli upload --fqbn 'esp32:esp32:esp32:UploadSpeed=115200' -p /dev/cu.usbserial-110 firmware/esp32_pano
arduino-cli monitor -p /dev/cu.usbserial-110 -c baudrate=115200
```
- Arduino-ESP32 **core 4.x**: API BLE mới `BLE.h` (`BLE.begin`, `BLE.createServer`, `BLEProperty::Write | BLEProperty::Notify`). Core 2.x dùng `BLEDevice::init` + `BLEServerCallbacks` — không trộn code của hai core.
- ESP-IDF/NimBLE (production, tiết kiệm RAM): `NimBLEDevice::init`, `NimBLEServer`, `NimBLECharacteristic::setValue/notify`, các callback tương tự về logic.
- Nên bật `CORE_DEBUG_LEVEL`/Serial log 115200 và ghi log lệnh ngắn gọn (không log trong ngắt/callback).

### 4.2 Firmware tối giản (Arduino-ESP32 4.x `BLE.h`)

```cpp
#include <BLE.h>

static const char *DEVICE_NAME = "MY_ESP32";
static const BLEUUID SERVICE_UUID("2f5a8c10-7c1e-4a2b-9d3f-5b6c7d8e9f01");
static const BLEUUID CHAR_UUID("2f5a8c10-7c1e-4a2b-9d3f-5b6c7d8e9f02");

BLEServer server;
BLECharacteristic controlChr;

// Incoming line buffer: onWrite runs in BLE task, loop() consumes it.
portMUX_TYPE lineMux = portMUX_INITIALIZER_UNLOCKED;
char incomingLine[80];
bool incomingReady = false;

// Pending async reply (moved in loop, never block inside onWrite)
String pendingSeq;
unsigned long actionDoneAt = 0;
int targetAngle = 90;

void sendReply(const String &seq, const String &body) {
  controlChr.setValue("#" + seq + " " + body);
  controlChr.notify();
}

void sendOK(const String &seq, const String &data = "") {
  sendReply(seq, data.length() ? ("OK " + data) : "OK");
}

void handleCommand(const String &seq, const String &cmd, const String &args) {
  if (cmd == "PING") { sendOK(seq); return; }
  if (cmd == "STATUS") { sendOK(seq, "T=" + String(targetAngle) + " B=0"); return; }
  if (cmd == "MOVE_T") {
    if (pendingSeq.length()) { sendReply(seq, "ERR busy"); return; }
    targetAngle = constrain(args.toInt(), 0, 180);
    // code thật: ghi PWM servo tại đây (servo.writeMicroseconds(...))
    pendingSeq = seq;
    actionDoneAt = millis() + 120 + 2 * 180;  // ước lượng settle, không delay()
    return;
  }
  if (cmd == "B_STOP") { /* dừng servo, đặt neutral */ sendOK(seq); return; }
  sendReply(seq, "ERR unknown");
}

void handleLine(String line) {
  line.trim();
  if (line.isEmpty() || !line.startsWith("#")) { sendReply("0", "ERR bad_frame"); return; }
  int sp = line.indexOf(' ');
  if (sp < 0) { sendReply(line.substring(1), "ERR bad_frame"); return; }
  String seq = line.substring(1, sp);
  String rest = line.substring(sp + 1);
  rest.trim();
  int sp2 = rest.indexOf(' ');
  String cmd  = (sp2 < 0 ? rest : rest.substring(0, sp2));
  String args = (sp2 < 0 ? "" : rest.substring(sp2 + 1));
  cmd.toUpperCase();
  handleCommand(seq, cmd, args);
}

void setup() {
  Serial.begin(115200);
  pinMode(LED_BUILTIN, OUTPUT);

  if (!BLE.begin(DEVICE_NAME)) { Serial.println("BLE init failed"); return; }
  server = BLE.createServer();
  if (!server) { Serial.println("BLE server failed"); return; }

  server.onConnect([](BLEServer s, const BLEConnInfo &c) {
    // Không gửi notify / không block trong callback connect.
    Serial.println("BLE connected");
  });
  server.onDisconnect([](BLEServer s, const BLEConnInfo &c, uint8_t reason) {
    pendingSeq = "";                 // huỷ reply đang chờ
    // DỪNG MOTOR/ACTUATOR NGAY tại đây (failsafe)
    Serial.println("BLE disconnected");
    BLE.startAdvertising();          // cho phép app reconnect
  });

  BLEService svc = server.createService(SERVICE_UUID);
  if (!svc) { Serial.println("BLE service failed"); return; }
  controlChr = svc.createCharacteristic(
    CHAR_UUID,
    BLEProperty::Write | BLEProperty::Notify,
    BLEPermission::WriteOpen
  );
  if (!controlChr) { Serial.println("BLE char failed"); return; }

  controlChr.onWrite([](BLECharacteristic c, const BLEConnInfo &conn) {
    String s = c.getStringValue();
    s.trim();
    if (s.isEmpty() || s.length() > 64) return;
    portENTER_CRITICAL(&lineMux);
    if (!incomingReady) {
      strncpy(incomingLine, s.c_str(), sizeof(incomingLine) - 1);
      incomingLine[sizeof(incomingLine) - 1] = '\0';
      incomingReady = true;
    }
    portEXIT_CRITICAL(&lineMux);
  });

  if (!server.start()) { Serial.println("BLE start failed"); return; }
  BLEAdvertising adv = BLE.getAdvertising();
  adv.addServiceUUID(SERVICE_UUID);
  adv.start();
  Serial.println("BLE ready");
}

void loop() {
  String line; bool has = false;
  portENTER_CRITICAL(&lineMux);
  if (incomingReady) { line = String(incomingLine); incomingReady = false; has = true; }
  portEXIT_CRITICAL(&lineMux);
  if (has) handleLine(line);

  // Non-blocking completion of async commands
  if (pendingSeq.length() && millis() >= actionDoneAt) {
    sendOK(pendingSeq);
    pendingSeq = "";
  }
  // TODO: đọc sensor/OLED ở đây, chỉ khi rảnh; tránh delay() dài trong loop()
}
```

Bắt buộc khi làm firmware thật:
- `onWrite` không `delay`, không điều khiển servo trực tiếp, không `notify` dài; chỉ buffer.
- `notify` gửi từ `loop()`/task sau khi xử lý; firmware gửi `OK` sau khi lệnh cơ khí hoàn tất hoặc tự dừng.
- Failsafe: dừng actuator khi disconnect + giới hạn thời gian chạy tối đa (`millis()`), cân nhắc `esp_task_wdt`.
- Kiểm tra `BLE.begin` / `server.start()` / `adv.start()` trả về truthy (BTStatus), không bỏ qua.
- `BLEServer`/`BLECharacteristic` giữ biến toàn cục, không để biến local rồi bind callback.

### 4.3 Phần cứng, nguồn và antenna (pitfall thật)
- **Sụt áp khi servo/motor khởi động** → ESP32 reboot giữa chừng, BLE drop không có thông báo. Cách ly nguồn motor (5V riêng, dòng đủ), tụ 470–1000µF sát chân nguồn servo, dây to, **nối chung GND** với ESP32. Nếu thấy disconnect ngẫu nhiên đúng lúc motor quay: nghi brownout trước tiên.
- Logic 3.3V: chân ESP32 GPIO 3.3V; không cấp 5V vào GPIO. Chân PWM servo nối trực tiếp tín hiệu (Servo dùng nguồn riêng).
- Servo 360° continuous không có feedback góc: không dead-reckoning bằng lệnh `MOVE`; dùng `PULSE thời lượng` + cảm biến (gyro/IMU/camera) closed-loop.
- I2C OLED/display có thể block loop vài ms–chục ms; chỉ cập nhật khi rảnh, tần suất thấp, tránh trong lúc đang chờ response.
- Giữ dây servo/nguồn xa vùng antenna ESP32; đặt antenna ở mép board; che kim loại làm giảm tầm xa.
- Flash qua USB-UART clone: `UploadSpeed=115200`; 921600 có thể fail.

## 5. App mobile — iOS Swift 6 / SwiftUI

### 5.1 Cấu hình bắt buộc
- Info.plist: `NSBluetoothAlwaysUsageDescription` = "Dùng Bluetooth để kết nối thiết bị ESP32..." (Xcode build setting `INFOPLIST_KEY_NSBluetoothAlwaysUsageDescription` cho cả Debug/Release).
- Chỉ thêm `UIBackgroundModes` → `bluetooth-central` khi thực sự cần chạy nền; app capture/điều khiển nên `UIApplication.shared.isIdleTimerDisabled = true` để màn hình không ngủ.
- iOS **không cho phép đặt MTU**; CoreBluetooth tự đàm phán. Payload notify mặc định 20 byte; giữ frame ngắn hoặc chunk.
- Scan `scanForPeripherals(withServices: [serviceUUID])` phải khớp **service UUID firmware advertise**; nếu firmware chỉ advertise tên thì scan theo tên (tốn pin hơn).

### 5.2 BLE client chuẩn (retain peripheral để reconnect nhanh)

```swift
import Foundation
import CoreBluetooth

@Observable
@MainActor
final class BLELink: NSObject {
    enum State: Equatable { case disconnected, connecting, connected, error(String) }
    private(set) var state: State = .disconnected
    static let shared = BLELink()
    static let deviceName = "MY_ESP32"
    static let serviceUUID = CBUUID(string: "2f5a8c10-7c1e-4a2b-9d3f-5b6c7d8e9f01")
    static let charUUID    = CBUUID(string: "2f5a8c10-7c1e-4a2b-9d3f-5b6c7d8e9f02")

    private var central: CBCentralManager?
    private var peripheral: CBPeripheral?
    private var controlChar: CBCharacteristic?
    private var scanning = false
    private var eventQueue: [String] = []
    private struct Waiter { let id: UInt64; let match: (String) -> Bool; let cont: CheckedContinuation<String?, Never> }
    private var waiter: Waiter?
    private var waiterId: UInt64 = 0
    private var seq: Int = 0

    var isConnected: Bool { if case .connected = state { return true }; return false }

    override init() { super.init() }

    func connect() async {
        eventQueue.removeAll(); failPendingWaiter(); state = .connecting
        if central == nil {
            central = CBCentralManager(delegate: self, queue: .main, options: nil)
        } else if central?.state == .poweredOn {
            if let p = peripheral {                 // fast path: reconnect không quét lại
                p.delegate = self
                central?.connect(p, options: nil)
            } else {
                startScan()
            }
        }
        for _ in 0..<100 {                          // timeout 10s
            if case .connected = state { return }
            if case .error = state { return }
            try? await Task.sleep(nanoseconds: 100_000_000)
        }
        central?.stopScan(); scanning = false
        if !isConnected { state = .error("Không tìm thấy \(Self.deviceName)") }
    }

    func disconnect() {
        central?.stopScan(); scanning = false
        if let p = peripheral { central?.cancelPeripheralConnection(p) }
        peripheral = nil; controlChar = nil; eventQueue.removeAll(); failPendingWaiter(); state = .disconnected
    }

    private func startScan() {
        guard let c = central, !scanning, !isConnected else { return }
        scanning = true
        c.scanForPeripherals(withServices: [Self.serviceUUID], options: nil)
    }

    func request(_ command: String, timeout: TimeInterval = 5) async -> String? {
        guard isConnected, let p = peripheral, let ch = controlChar else { return nil }
        failPendingWaiter(); eventQueue.removeAll()
        seq += 1
        let prefix = "#\(seq) ", frame = "#\(seq) \(command)"
        guard let data = frame.data(using: .utf8) else { return nil }
        p.writeValue(data, for: ch, type: .withResponse)   // write with response để biết lỗi ghi

        waiterId &+= 1; let id = waiterId
        let line = await withCheckedContinuation { cont in
            waiter = Waiter(id: id, match: { $0.hasPrefix(prefix) }, cont: cont)
            trySatisfyWaiter()
            Task { [weak self] in
                try? await Task.sleep(nanoseconds: UInt64(timeout * 1_000_000_000))
                guard let self, self.waiter?.id == id else { return }
                let current = self.waiter!; self.waiter = nil; self.eventQueue.removeAll()
                current.cont.resume(returning: nil)
            }
        }
        guard let line else { return nil }
        let rest = String(line.dropFirst(prefix.count))
        if rest == "OK" { return "" }
        if rest.hasPrefix("OK ") { return String(rest.dropFirst(3)) }
        return nil                                         // ERR
    }

    private func trySatisfyWaiter() {
        guard let current = waiter, let idx = eventQueue.firstIndex(where: current.match) else { return }
        let line = eventQueue.remove(at: idx); waiter = nil; current.cont.resume(returning: line)
    }

    private func failPendingWaiter() {
        guard let current = waiter else { return }
        waiter = nil; current.cont.resume(returning: nil)
    }
}

extension BLELink: @preconcurrency CBCentralManagerDelegate, @preconcurrency CBPeripheralDelegate {
    nonisolated func centralManagerDidUpdateState(_ central: CBCentralManager) {
        let st = central.state
        Task { @MainActor in
            guard case .connecting = self.state else { return }
            switch st {
            case .poweredOn: self.startScan()
            case .poweredOff: self.state = .error("Bluetooth đang tắt")
            case .unauthorized: self.state = .error("Chưa cấp quyền Bluetooth")
            default: break
            }
        }
    }
    nonisolated func centralManager(_ c: CBCentralManager, didDiscover p: CBPeripheral,
                                    advertisementData: [String: Any], rssi: NSNumber) {
        Task { @MainActor in
            guard !self.isConnected else { return }
            c.stopScan(); self.scanning = false
            self.peripheral = p; p.delegate = self; c.connect(p, options: nil)
        }
    }
    nonisolated func centralManager(_ c: CBCentralManager, didConnect p: CBPeripheral) {
        Task { @MainActor in p.delegate = self; p.discoverServices([Self.serviceUUID]) }
    }
    nonisolated func centralManager(_ c: CBCentralManager, didDisconnectPeripheral p: CBPeripheral, error: Error?) {
        Task { @MainActor in
            self.controlChar = nil            // giữ peripheral để reconnect trực tiếp
            self.failPendingWaiter(); self.state = .disconnected
        }
    }
    nonisolated func peripheral(_ p: CBPeripheral, didDiscoverServices error: Error?) {
        Task { @MainActor in
            guard let s = p.services?.first(where: { $0.uuid == Self.serviceUUID }) else { return }
            p.discoverCharacteristics([Self.charUUID], for: s)
        }
    }
    nonisolated func peripheral(_ p: CBPeripheral, didDiscoverCharacteristicsFor s: CBService, error: Error?) {
        Task { @MainActor in
            guard let ch = s.characteristics?.first(where: { $0.uuid == Self.charUUID }) else { return }
            self.controlChar = ch
            p.setNotifyValue(true, for: ch)   // PHẢI chờ isNotifying == true
        }
    }
    nonisolated func peripheral(_ p: CBPeripheral, didUpdateNotificationStateFor ch: CBCharacteristic, error: Error?) {
        Task { @MainActor in if error == nil && ch.isNotifying { self.state = .connected } }
    }
    nonisolated func peripheral(_ p: CBPeripheral, didUpdateValueFor ch: CBCharacteristic, error: Error?) {
        let text = ch.value.flatMap { String(data: $0, encoding: .utf8) }?.trimmingCharacters(in: .whitespacesAndNewlines)
        Task { @MainActor in
            guard let text, !text.isEmpty else { return }
            self.eventQueue.append(text); self.trySatisfyWaiter()
        }
    }
}
```

Lưu ý Swift 6:
- CoreBluetooth delegate là `nonisolated`; mọi chạm state phải bọc `Task { @MainActor in ... }`.
- `writeValue(..., type: .withResponse)` báo lỗi ghi qua `didWriteValueFor`; `.withoutResponse` có thể mất gói khi queue đầy.
- Chỉ set `.connected` trong `didUpdateNotificationStateFor` khi `ch.isNotifying == true`.
- Ghi log lỗi BLE ra file (không dùng `print`) để kéo ra Mac: `xcrun devicectl device copy from --device <UDID> --domain-type appDataContainer --domain-identifier <bundle> --source Documents/ble_log.txt --destination _tmp/ble_log.txt`.

### 5.3 Reconnect + resume cho apply auto runner
- Khi gửi lệnh mà `request()` trả `nil` do BLE vừa đứt: thay vì fail cả tác vụ, gọi `rig.connect()` (fast path đã giữ peripheral), chờ connected, gửi `STOP` + `STATUS` (hoặc `HOME_T` nếu thiết bị reboot), rồi **đo lại trạng thái thực** (gyro/camera/sensor) và tiếp tục vòng closed-loop. Không retry mù quáng pulse dài (có thể đã quay một phần trước khi mất link).
- Sau reconnect luôn đọc lại state thiết bị (hoặc command home/calibrate) vì ESP32 có thể đã reboot → mất mọi góc đã biết.
- Tăng số vòng tối đa của closed loop để chịu được 1–2 lần reconnect.

### 5.4 UX trạng thái kết nối (bắt buộc có)
- State `.connecting`: ẩn/disable nút connect, hiện `ProgressView()` + "Đang kết nối <tên>..." (capsule/row), animate `.animation(.easeInOut(duration: 0.2), value: rig.state)`.
- `.connected`: nút "Ngắt"; `.disconnected`: "Kết nối"; `.error`: hiện message đỏ + nút thử lại.
- Khi auto runner đang chạy mà BLE rớt tạm thời: vẫn hiện tiến trình + nút Dừng, trạng thái "Đang kết nối lại rig..." — không rớt ra màn hình connect.
- Chụp ảnh/feedback: haptic + âm thanh hệ thống (`AudioServicesPlaySystemSound(1108)`), nhớ âm thanh theo công tắc im lặng.
- Delay 1s sau khi motor dừng trước khi chụp/đọc cảm biến: cho servo nghỉ, lấy nét/exposure ổn định.

### 5.5 iOS pitfalls riêng
| Triệu chứng | Nguyên nhân | Fix |
|---|---|---|
| Scan không thấy | thiếu Info key; service UUID scan không khớp; Bluetooth tắt | thêm `NSBluetoothAlwaysUsageDescription`; dùng đúng service UUID |
| Connect nhưng mọi request timeout | gửi trước khi notify enabled | chỉ connected khi `isNotifying` |
| Timeout dù thiết bị trả lời | response cũ còn trong queue / match sai seq | clear queue trước request; match `#seq `; timeout theo waiter id |
| Reconnect chậm | mất `peripheral` → phải scan lại | giữ `CBPeripheral`, `central.connect(p)` trực tiếp |
| FW bị treo/reboot khi motor chạy | brownout nguồn servo | nguồn riêng + tụ + GND chung |
| App treo khi connect | block MainActor | BLE callback về main nhưng xử lý nặng đưa `Task.detached` |
| Mất kết nối khi khoá máy/nền | iOS suspend | `bluetooth-central` background mode + state restoration nếu cần; giữ màn hình sáng |

## 6. Mobile alternatives (Android / Flutter / React Native)

### 6.1 Android Kotlin (BluetoothGatt)
Manifest (API 31+):
```xml
<uses-permission android:name="android.permission.BLUETOOTH_SCAN"
                 android:usesPermissionFlags="neverForLocation" />
<uses-permission android:name="android.permission.BLUETOOTH_CONNECT" />
<!-- API <= 30: BLUETOOTH, BLUETOOTH_ADMIN, ACCESS_FINE_LOCATION + xin runtime -->
```
Luồng chuẩn: `BluetoothLeScanner.startScan(filters, settings, callback)` → `device.connectGatt(context, false, callback)` → `onConnectionStateChange(STATE_CONNECTED)` → `discoverServices()` → `onServicesDiscovered` → lấy characteristic → `setCharacteristicNotification(ch, true)` → ghi CCCD `0x2902` = `ENABLE_NOTIFICATION_VALUE` → `onDescriptorWrite` mới coi là ready → `writeCharacteristic(ch, bytes, WRITE_TYPE_DEFAULT)`.
```kotlin
// GATT callback (rút gọn; gọi requestMtu(247) sau khi connect để tăng payload)
override fun onServicesDiscovered(gatt: BluetoothGatt, status: Int) {
    val ch = gatt.getService(SERVICE_UUID)?.getCharacteristic(CHAR_UUID) ?: return
    gatt.setCharacteristicNotification(ch, true)
    val cccd = ch.getDescriptor(UUID.fromString("00002902-0000-1000-8000-00805f9b34fb"))
    cccd.value = BluetoothGattDescriptor.ENABLE_NOTIFICATION_VALUE
    gatt.writeDescriptor(cccd)              // chờ onDescriptorWrite rồi mới write lệnh
}
override fun onCharacteristicChanged(gatt: BluetoothGatt, ch: BluetoothGattCharacteristic, value: ByteArray) {
    // API 33+; parse "#<seq> OK ..." → khớp seq, resume continuation/CompletableDeferred
}
```
- Callback GATT chạy trên binder thread → đẩy state qua `StateFlow`/Handler main.
- Lỗi kinh điển: `GATT 133` (connect quá nhanh, scan chưa stop, thiếu quyền) → `close()`, retry có backoff, có thể cần scan lại.
- Android phải tự ghi CCCD (iOS thì `setNotifyValue` lo).
- Android tự xin MTU (`requestMtu(247)`), iOS không.

### 6.2 Flutter (`flutter_blue_plus` — hoặc `flutter_reactive_ble`)
```dart
FlutterBluePlus.startScan(withServices: [Guid("2f5a8c10-7c1e-4a2b-9d3f-5b6c7d8e9f01")]);
final device = scanResult.device;
await device.connect();
final services = await device.discoverServices();
final ch = services.firstWhere((s) => s.uuid == G).characteristics.firstWhere((c) => c.uuid == G);
await ch.setNotifyValue(true);
ch.onValueReceived.listen((v) => parse(String.fromCharCodes(v)));   // match seq
await ch.write(utf8.encode('#1 PING'), withoutResponse: false);
```
- Xử lý `device.connectionState` stream để auto-reconnect; dùng cùng protocol seq-id với firmware.
- `permissions` cần xin quyền Bluetooth (Android 12+ `BLUETOOTH_SCAN/CONNECT`, iOS Info key).

### 6.3 React Native (`react-native-ble-plx`)
```js
bleManager.startDeviceScan([SERVICE_UUID], null, async (err, device) => {
  if (!device) return;
  await device.connect();
  await device.discoverAllServicesAndCharacteristics();
  device.monitorCharacteristicForService(SERVICE_UUID, CHAR_UUID, (e, ch) => parse(base64.decode(ch.value)));
  // writeCharacteristicWithResponseForService(...)
});
```

## 7. Phương án Wi-Fi / WebSocket / MQTT
- ESP32 SoftAP: `WiFi.softAP("PANO_...", "password")` → IP `192.168.4.1`; server HTTP (`WebServer.h`) hoặc WebSocket (`WebSocketsServer`). iPhone **không thể tự join** Wi-Fi từ app; user vào Cài đặt → Wi-Fi. Cần `NSLocalNetworkUsageDescription` (iOS 14+) khi gọi IP/mDNS mạng local; mDNS dùng `ESPmDNS` + `NSBonjourServices` (`_http._tcp`).
- ESP32 STA (cùng router): IP do DHCP (hiển thị trên OLED/log; hoặc mDNS `pano.local`). Thân thiện hơn SoftAP vì giữ internet; vẫn cần quyền Local Network.
- TCP/WebSocket: dùng newline-JSON (`{"id":5,"cmd":"move","args":[45]}`) hoặc giữ text `#seq CMD`; phải có heartbeat/ping + reconnect logic + đọc hết buffer (framing).
- MQTT: broker riêng (TLS 8883/443), LWT + retain của broker để biết online/offline; phù hợp telemetry nhiều client; không phù hợp cho điều khiển real-time cần độ trễ thấp nếu qua Internet.
- Khi nào đổi từ BLE sang Wi-Fi: payload liên tục > vài KB/s (ảnh, video, OTA) hoặc cần nhiều client. Có thể dùng BLE để cấu hình Wi-Fi credential cho ESP32 (BLE provisioning) rồi chuyển sang Wi-Fi data.

## 8. Troubleshooting nhanh (ESP32 ↔ Phone)

| Triệu chứng | Nguyên nhân thường gặp | Cách xử lý |
|---|---|---|
| App không scan thấy ESP32 | thiếu quyền/Info key; scan filter UUID khác advertise UUID; Bluetooth tắt; firmware chưa adv | nRF Connect/LightBlue quét; kiểm tra `adv.addServiceUUID`; thêm key; scan không filter để thử |
| Connect thành công nhưng mọi lệnh timeout | chưa subscribe notify (iOS chưa `setNotifyValue`/Android chưa ghi CCCD) | chỉ connected sau `isNotifying`/`onDescriptorWrite` |
| Notify không nhận | characteristic thiếu property `Notify`; CCCD chưa ghi trên Android; payload > MTU | kiểm tra properties; `setNotifyValue`; `requestMtu`; frame < 20 byte |
| Thiết bị đứt lúc motor/servo chạy | brownout nguồn, dây mass chung kém | nguồn servo riêng + tụ + GND chung; thử chạy motor dây nguồn ngoài |
| App fail cả phiên khi mất BLE giữa chừng | code coi 1 lỗi request là chết | auto reconnect + resync `STATUS`/sensor + tiếp tục closed-loop |
| Reconnect 5–10s | xoá peripheral → scan lại | giữ `CBPeripheral` + `connect(p)`; firmware `startAdvertising()` trong onDisconnect |
| Firmware treo vài giây sau mỗi lệnh | `delay()`/OLED/Cập nhật nặng trong `loop()`/callback | state machine non-blocking; OLED khi rảnh; không gọi notify trong onWrite |
| Android `GATT 133` | connect/close quá nhanh, scan chưa stop, thiếu quyền | stop scan, close gatt, retry có delay; kiểm tra quyền |
| Swift compile lỗi MainActor isolation | delegate nonisolated gọi vào @MainActor | bọc `Task { @MainActor in ... }` |
| App không thấy notify sau reconnect | chưa discover lại characteristic/notify | chạy lại full flow discover → subscribe trên mỗi connection |
| Kéo dài timeout nhưng thiết bị không trả lời | sai seq/không parse trim whitespace; queue còn response cũ | clear queue; match prefix `#seq `; log TX/RX |
| UI đứng khi bấm connect | xử lý/await trên MainActor có sleep/blocking | dùng async state + `Task.sleep`; nặng đưa `Task.detached` |

## 9. Checklist dự án mới (ESP32 + Mobile)

- [ ] Chọn transport theo bảng §1; ghi rõ lý do vào docs dự án.
- [ ] Chốt UUID service/characteristic, properties (`Write | Notify`), tên advertise, MTU/chunk.
- [ ] Chốt protocol: frame `#<seq> CMD`, bảng lệnh, response, timeout, lỗi, quy tắc sau reconnect (`STATUS`/`HELLO`).
- [ ] Firmware: init BLE kiểm tra lỗi, onWrite chỉ buffer, loop xử lý non-blocking, advertise lại onDisconnect, failsafe motor + timeout, log serial 115200.
- [ ] Phần cứng: nguồn servo/motor tách khỏi ESP32, GND chung, tụ lọc, giữ dây xa antenna.
- [ ] Mobile: Info/Manifest permissions, state machine (connecting/connected/error) chỉ connected sau notify, request seq + timeout, fast reconnect, loading UI, log file.
- [ ] Test thủ công: nRF Connect ping/echo trước; app connect; rút nguồn ESP32 giữa lệnh; khoá màn hình; chạy motor nặng; đo thời gian reconnect.
- [ ] Ghi protocol + UUID + lệnh vào `docs/` repo để agent/dev sau đọc lại được.

## 10. Tham chiếu thực chiến OpenPano (đã chạy thật)
- Firmware: `firmware/esp32_pano/esp32_pano.ino` (BLE GATT v2 `BLE.h`), `motors.ino` (servo T 180° positional, servo B 360° continuous bằng `writeMicroseconds`), `config.h`; protocol doc `docs/RIG_PROTOCOL.md`.
- Mobile: `openpano/ESP32RigController.swift` (CoreBluetooth central, seq-id, timeout, fast direct reconnect), `openpano/AutoCaptureRunner.swift` (closed-loop yaw bằng ARKit yaw + closed-loop pitch bằng ARKit pitch, auto-reconnect giữa chừng), `openpano/AutoRigView.swift` (loading state + debug log), `openpano/PanoramaGalleryView.swift` (Settings connect UI).
- Bài học đã trả giá: BLE WiFi TCP thay bằng BLE GATT để iPhone giữ internet; servo B phải dùng `B_PULSE` thời lượng chính xác + closed-loop cảm biến (không dead-reckoning); BLE drop giữa `B_PULSE` do sụt áp/dây nguồn → auto reconnect + HOME_T + re-verify sensor; 1s delay trước chụp cho servo nghỉ + autofocus; bật `isAutoFocusEnabled` tường minh; âm thanh môi lần chụp `AudioServicesPlaySystemSound(1108)`; app lock portrait + overlay rotate thủ công cần hiểu rõ preview ARView không bị SwiftUI `rotationEffect` xoay.
- Chi tiết CoreBluetooth + GATT server từng dòng: `skill: ble-connection`; chi tiết rig + flash: `skill: esp32-rig-control`.
