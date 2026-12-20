---
name: ble-connection
description: "Code kết nối Bluetooth BLE giữa iOS (CoreBluetooth central) và ESP32 (BLE GATT server) theo protocol seq-id: UUID service/characteristic, subscribe notify, write with response, khớp response theo seq, timeout/reconnect, quyền Bluetooth, pitfall SwiftUI @MainActor isolation. Actions: implement, setup, connect, debug, fix. Keywords: bluetooth, ble, corebluetooth, CBUUID, CBCentralManager, CBPeripheral, GATT, write characteristic, notify, BLE ESP32, SwiftUI bluetooth, NSBluetoothAlwaysUsageDescription, BLE timeout, B_START, rig BLE"
argument-hint: "[ios|esp32|debug]"
metadata:
  author: duyvo26
  version: "1.0.0"
---

# Skill: Code kết nối Bluetooth BLE (iOS ↔ ESP32)

## Khi nào dùng
- Viết/lớp điều khiển thiết bị ESP32/Arduino qua Bluetooth từ app iOS SwiftUI.
- Debug kết nối BLE: không scan thấy, connect xong không gửi lệnh, timeout, notify không nhận.
- Cần thay WiFi TCP bằng BLE để iPhone giữ internet.

## Kiến trúc chuẩn (đã dùng trong OpenPano)
- ESP32 = GATT server (advertise tên thiết bị + service UUID).
- iPhone = CoreBluetooth central: scan service UUID → connect → discover service/characteristic → `setNotifyValue(true)` → chờ `isNotifying == true` → mới state `.connected` → gửi frame bằng `writeValue(..., type: .withResponse)` → nhận notify ở `didUpdateValueFor`.
- Protocol nên có **request id**: `#<seq> <CMD> [args]` ↔ `#<seq> OK [data]` / `#<seq> ERR`. Không phụ thuộc thứ tự line, tránh khớp nhầm response cũ, timeout theo từng request.

## iOS Swift (Swift 6 / SwiftUI default MainActor)
File mẫu: `ESP32RigController.swift` trong repo `openpano-swift`.

Key points:
```swift
import Foundation
import CoreBluetooth

@Observable
@MainActor
final class ESP32RigController: NSObject {
    enum State: Equatable { case disconnected, connecting, connected, error(String) }
    private(set) var state: State = .disconnected
    static let shared = ESP32RigController()
    static let serviceUUID = CBUUID(string: "2f5a8c10-7c1e-4a2b-9d3f-5b6c7d8e9f01")
    static let charUUID    = CBUUID(string: "2f5a8c10-7c1e-4a2b-9d3f-5b6c7d8e9f02")
    private var central: CBCentralManager?
    private var peripheral: CBPeripheral?
    private var controlChar: CBCharacteristic?
    private var eventQueue: [String] = []
    private struct Waiter { let id: UInt64; let match: (String) -> Bool; let cont: CheckedContinuation<String?, Never> }
    private var waiter: Waiter?

    override init() { super.init() }

    func connect() async {
        state = .connecting
        if central == nil {
            central = CBCentralManager(delegate: self, queue: .main, options: nil)
        } else if central?.state == .poweredOn {
            central?.scanForPeripherals(withServices: [Self.serviceUUID], options: nil)
        }
        // poll state tối đa 10s; timeout -> central?.stopScan(); state = .error(...)
    }

    func request(_ command: String, timeout: TimeInterval = 5) async -> String? {
        guard isConnected, let p = peripheral, let ch = controlChar else { return nil }
        // seqCounter += 1; frame = "#\(seq) \(command)"
        // p.writeValue(frame.data(using: .utf8)!, for: ch, type: .withResponse)
        // waiter match line.hasPrefix("#\(seq) ") + timeout Task theo waiter.id
        // parse rest: "OK" / "OK data" -> data; "ERR ..." -> nil + log
    }
}

extension ESP32RigController: @preconcurrency CBCentralManagerDelegate, @preconcurrency CBPeripheralDelegate {
    nonisolated func centralManagerDidUpdateState(_ central: CBCentralManager) {
        let st = central.state
        Task { @MainActor in self.handleCentralState(st) }
    }
    nonisolated func centralManager(_ c: CBCentralManager, didDiscover p: CBPeripheral,
                                    advertisementData: [String: Any], rssi: NSNumber) {
        Task { @MainActor in
            c.stopScan(); self.peripheral = p; p.delegate = self; c.connect(p, options: nil)
        }
    }
    nonisolated func centralManager(_ c: CBCentralManager, didConnect p: CBPeripheral) {
        Task { @MainActor in p.delegate = self; p.discoverServices([Self.serviceUUID]) }
    }
    nonisolated func peripheral(_ p: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        Task { @MainActor in
            guard let ch = service.characteristics?.first(where: { $0.uuid == Self.charUUID }) else { return }
            self.controlChar = ch
            p.setNotifyValue(true, for: ch)   // CHỜ isNotifying == true
        }
    }
    nonisolated func peripheral(_ p: CBPeripheral, didUpdateNotificationStateFor ch: CBCharacteristic, error: Error?) {
        Task { @MainActor in if ch.isNotifying { self.state = .connected } }
    }
    nonisolated func peripheral(_ p: CBPeripheral, didUpdateValueFor ch: CBCharacteristic, error: Error?) {
        let text = ch.value.flatMap { String(data: $0, encoding: .utf8) }
        Task { @MainActor in if let text { self.handleIncoming(text.trimmingCharacters(in: .whitespacesAndNewlines)) } }
    }
}
```

Bắt buộc:
- Info.plist: `NSBluetoothAlwaysUsageDescription` (project pbxproj `INFOPLIST_KEY_NSBluetoothAlwaysUsageDescription` cho Debug & Release). Thiếu → scan fail/không hiện prompt.
- Delegate của CoreBluetooth gọi trên queue `.main`; nhưng trong Swift 6 default MainActor isolation vẫn khai báo `nonisolated func` rồi `Task { @MainActor in ... }` để tránh lỗi isolation.
- Chỉ coi là connected sau khi **notify đã bật** (`didUpdateNotificationStateFor isNotifying == true`), không phải ngay khi TCP/BLE connect.
- Mỗi request có seq; `eventQueue` nhận mọi notify, waiter chỉ match prefix `#seq `; timeout Task phải check đúng `waiter.id` để không resume nhầm continuation.
- `write` nên dùng `.withResponse` để biết lỗi ghi; characteristic firmware cần property `Write | Notify`.
- Payload notify nhỏ hơn MTU-3 (mặc định 20 bytes); frame ngắn (`#12 OK T=180 B=1` ~17 bytes) an toàn. Nếu dài hơn phải request MTU.

## ESP32 BLE GATT server (arduino-esp32 core 4.0 `BLE.h` API)
File mẫu: `firmware/esp32_pano/esp32_pano.ino`.
```cpp
#include <BLE.h>
static const BLEUUID SERVICE_UUID("...");
static const BLEUUID CHAR_UUID("...");
BLEServer server;
BLECharacteristic chr;

BLE.begin("ESP32_PANO");                  // BTStatus truthy nếu OK
server = BLE.createServer();
server.onConnect([](BLEServer s, const BLEConnInfo &c) { /* reset state, stop motor */ });
server.onDisconnect([](BLEServer s, const BLEConnInfo &c, uint8_t reason) {
    /* stop motor, clear pending */
    BLE.startAdvertising();               // restart advertise để app connect lại
});
BLEService svc = server.createService(SERVICE_UUID);
chr = svc.createCharacteristic(CHAR_UUID,
    BLEProperty::Write | BLEProperty::Notify,
    BLEPermission::WriteOpen);            // no pairing, open
chr.onWrite([](BLECharacteristic c, const BLEConnInfo &conn) {
    String s = c.getStringValue();
    // copy vào buffer + flag dưới portMUX critical section (BLE callback chạy ở task khác)
});
server.start();
BLEAdvertising adv = BLE.getAdvertising();
adv.addServiceUUID(SERVICE_UUID);
adv.start();
```
Gửi response (gọi trong loop, không nên gọi trong onWrite để tránh delay ATT write trên NimBLE):
```cpp
void sendLine(const String &s) {
    chr.setValue(s);
    chr.notify();     // nhận được nếu client đã subscribe notify
}
```
Lưu ý:
- `BLEProperty::Write` = write with response; `WriteNR` = without response.
- `BLE.begin(name)` trả `BTStatus`; kiểm tra giả (truthy).
- `BLE.startAdvertising()`/`adv.start()` trả `BTStatus`.
- Core 4.0 đổi API so với core 2.x (`BLEDevice::init`, `BLEServerCallbacks` kế thừa) — dùng đúng `BLE.h` cho core 4.x; xem example tại `~/Library/Arduino15/packages/esp32/hardware/esp32/<ver>/libraries/BLE/examples/Server`.
- Callback onWrite không được block lâu; buffer lệnh và xử lý trong `loop()`.

## Quy trình test
1. App scan tìm tên/service → connect → subscribe notify → state connected.
2. Gửi `#1 PING` → chờ `#1 OK`.
3. `#2 STATUS` → `OK T=<deg> B=<0|1>`.
4. `#3 MOVE_T 45` → `OK` khi servo tới; `#4 HOME_T` → `OK`.
5. `#5 B_START 1 10` → `OK` ngay; `#6 B_STOP` → `OK`.
6. Debug log file trên app + `devicectl device copy from ... Documents/rig_log.txt`.

## Pitfall nhanh
| Lỗi | Nguyên nhân | Fix |
|---|---|---|
| Không scan thấy | thiếu quyền Bluetooth, service UUID đặt trong `withServices` sai | thêm Info key; dùng đúng CBUUID/service UUID |
| Connect xong báo connected nhưng timeout | gửi lệnh trước khi notify enabled | chỉ set `.connected` khi `isNotifying` |
| Timeout dù thiết bị có trả lời | không match seq / response cũ trong queue | clear eventQueue trước request, match `#seq `, timeout theo waiter id |
| Gửi lệnh trong onWrite bị chậm | notify trong callback write | buffer lệnh → xử lý trong loop |
| Mất kết nối, không tìm lại được | firmware không advertise lại | gọi `BLE.startAdvertising()` trong onDisconnect |
| Motor quay mãi khi mất app | thiếu failsafe | `stopB()` khi disconnect + safety timeout firmware |
