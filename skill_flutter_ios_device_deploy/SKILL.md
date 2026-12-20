---
name: flutter-ios-device-deploy
description: "Build, cài và chạy app iOS (Flutter hoặc native SwiftUI/Xcode) lên iPhone thật qua devicectl/Xcode: build release, verify version/build, tránh treo do devicectl im lặng + flutter run resident, xử lý lỗi ký/tin cậy (error 3, trust profile khi máy đang nối Wi-Fi không internet), và cấu hình ARKit chất lượng cao (4K không cần LiDAR, autofocus). Actions: build, install, launch, verify, fix. Keywords: flutter ios, xcode swiftui, cài app lên iphone, devicectl, xcodebuild, CODE_SIGNING_ALLOWED, flutter run treo, fvm engine.stamp, trust profile, chưa xác minh, error 3, ARKit 4K, recommendedVideoFormatFor4KResolution, autofocus"
argument-hint: "[build|install|launch|verify|arkit] [device-udid]"
metadata:
  author: duyvo26
  version: "1.0.0"
---

# Skill: Build & cài app Flutter lên iPhone thật (tránh treo)

## Khi nào dùng

- Cần đưa bản Flutter mới lên iPhone thật (không phải simulator).
- Lệnh `flutter install` / `flutter run` "đứng im" không rõ tiến trình.
- App cài xong nhưng mở bị `FBSOpenApplicationErrorDomain error 3` (chưa tin cậy).
- Cần app quét/chụp ảnh chất lượng cao bằng ARKit (4K, không cần LiDAR).

## 1. Chuẩn bị (1 phút, tránh 90% lỗi treo)

```bash
xcrun devicectl list devices            # phải thấy UDID, state available/paired + connected
# iPhone: mở khoá màn hình, cùng Wi-Fi, Developer Mode = On
```

- `transportType: localNetwork` → tunnel chỉ mở khi máy **đang mở khoá**; khoá máy giữa lúc cài = treo im lặng.
- Máy đang kết nối bằng cáp thì ổn định hơn Wi-Fi.

## 2. Build release

```bash
cd <app_dir>
export PATH="$HOME/fvm/default/bin:$PATH"      # nếu dùng fvm
flutter pub get
flutter build ios --release                    # ~2 phút; ký tự động theo DEVELOPMENT_TEAM trong project
```

Kết quả: `build/ios/iphoneos/Runner.app`. Nếu lỗi `Signing ... requires a development team`
→ mở Xcode `Runner.xcworkspace` → Signing & Capabilities → chọn Team, không sửa pbxproj bằng tay.

## 3. Cài lên máy — ưu tiên devicectl, KHÔNG dùng `flutter run` chỉ để cài

```bash
# Nhanh, không resident, có tiến trình rõ ràng:
xcrun devicectl device install app --device <UDID> build/ios/iphoneos/Runner.app

# Hoặc (cần cache SDK ghi được):
flutter install -d <UDID>
```

`flutter run` chỉ dùng khi cần xem log runtime — nó **resident**, không tự thoát.

## 4. Verify đã cài đúng bản

```bash
/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" -c "Print :CFBundleVersion" \
  build/ios/iphoneos/Runner.app/Info.plist

xcrun devicectl device info apps --device <UDID> | grep -i <bundle>
# Kỳ vọng: <AppName> <bundle> 1.3.1 20261205
```

**Luôn bump version trước khi rebuild** (`pubspec.yaml: version: 1.3.1+20261205`), nếu không
số build trùng bản cũ → không phân biệt được đã cài bản mới hay chưa.

## 5. Chạy app

```bash
xcrun devicectl device process launch --device <UDID> <bundle>   # trả về ngay
```

Lần đầu mở thường lỗi:

```
Unable to launch ... invalid code signature, inadequate entitlements
or its profile has not been explicitly trusted by the user (error 3)
```

→ Trên iPhone: **Cài đặt → Cài đặt chung → VPN & Quản lý thiết bị → Apple Development: … → Tin cậy**.
**Mỗi lần cài lại (uninstall/install) có thể phải tin cậy lại** — đây là trust của app, không phải lỗi build.

## 6. Vì sao "treo"? (3 nguyên nhân thật, đo được)

| Hiện tượng | Nguyên nhân | Cách tránh |
|---|---|---|
| In `Uninstalling old version...` rồi im 1–3 phút | devicectl cài qua mạng, không in progress | Chờ, hoặc dùng `devicectl device install app` (in rõ hơn); mở khoá máy trước |
| Lệnh dài "no new output" dù vẫn chạy | `\| tail -N` buffer tới EOF | Bỏ `tail`; hoặc tee ra file rồi đọc file |
| Job cứ `running` mãi không kết thúc | `flutter run` resident (stream log) | Chỉ dùng khi cần log; cài bằng devicectl, chạy bằng `process launch` |
| Chờ lâu bất thường | chạy 2 lệnh cùng lúc trên 1 device (install + run) | Tuần tự, đợi lệnh trước thoát hẳn (`pgrep -f "flutter (run|install)"`) |

Kiểm tra còn process treo: `pgrep -af "flutter (run|install)|xcodebuild|devicectl"` → kill nếu cần.

## 7. Sandbox & fvm (lỗi hay gặp khi agent tự chạy)

`flutter` ghi `$FLUTTER_ROOT/bin/cache/engine.stamp` → sandbox chỉ-workspace sẽ chặn:

```
Operation not permitted: .../bin/cache/engine.stamp.tmp.NNN
```

- Lệnh `flutter ...` phải chạy với quyền mở rộng (`danger-full-access`) kèm lý do.
- **Subagent thường không có quyền này** → nếu ủy quyền cho subagent, nó sẽ dừng ở bước
  `touch` probe. Khi đó main agent tự chạy, ghi rõ lý do trong báo cáo.
- `dart analyze` chạy được bằng SDK thuần (`.../bin/cache/dart-sdk/bin/dart analyze lib`) khi
  flutter CLI bị chặn — dùng để verify code trước khi build.

## 8. ARKit: 4K không cần LiDAR + autofocus

```swift
// 4K chỉ khi iOS 16+ / iPhone 11+; ARKit KHÔNG cấp sceneDepth ở 4K
if #available(iOS 16.0, *),
   let f = ARWorldTrackingConfiguration.recommendedVideoFormatFor4KResolution {
    cfg.videoFormat = f                 // 3840×2160 @30
    cfg.frameSemantics.remove(.sceneDepth)
    cfg.sceneReconstruction = []        // tắt LiDAR mesh
}                                        // nil → giữ 1920×1440 (fallback, không crash)

// Lấy nét: ARKit không có API focus, dùng AVCaptureDevice của camera wide
device.focusMode = .continuousAutoFocus
device.focusPointOfInterest = CGPoint(x: 0.5, y: 0.5)   // tâm khung
```

- Ảnh still nét nhất: `ARSession.captureHighResolutionFrame` (~12MP) — **FOV khác frame video**,
  phải lấy intrinsics theo từng ảnh.
- 4K = không depth → pipeline server phải chạy nhánh "MVS-only" (3DGS/Nerfstudio vẫn train được).
- Upload tăng: ~216 ảnh 4K JPEG ≈ 0.4–0.7 GB; SfM chậm ~2×.

## 9. App native Xcode/SwiftUI (không phải Flutter)

- Build ký bình thường bằng Xcode/scheme (ví dụ `xcodebuild -project <App>.xcodeproj -scheme <App> -configuration Debug -destination 'generic/platform=iOS' -allowProvisioningUpdates build`) rồi cài bằng `xcrun devicectl device install app --device <UDID> <path>/<App>.app`.
- Thường phải sửa `DEVELOPMENT_TEAM` và `PRODUCT_BUNDLE_IDENTIFIER` trong project cho khớp tài khoản (dev `duyv145@icloud.com`, bundle `com.duyvo26.<app>`). Các key này thường chỉnh được bằng cách sửa `project.pbxproj` (thay toàn bộ bundle cũ/team cũ) — nhớ commit hoặc báo user.
- **KHÔNG build với `CODE_SIGNING_ALLOWED=NO`** để cài — app mất chữ ký → cài/launch lỗi. Luôn build có ký.
- **Trust profile cần internet**: nếu iPhone đang nối Wi-Fi AP của thiết bị khác (vd ESP32 `ESP32_PANO` không có internet), bấm "Tin cậy" sẽ báo chưa xác minh. Tắt AP → nối Wi-Fi có internet/mobile data → Settings → General → VPN & Device Management → Apple Development: duyv145@icloud.com → Trust → mới nối lại AP để test.
- Nếu `devicectl list devices` báo paired nhưng tunnel `unavailable`: iPhone phải **mở khoá + màn hình sáng** + cùng Wi-Fi + bật Developer Mode + Wireless Debugging; nếu vẫn không lên → cắm cáp USB pair lại một lần.
- App khoá portrait mà cần GUI xoay theo hướng máy: đừng dựa vào auto-rotate của iOS; nghe `UIDevice.current.orientation` (hoặc device motion) rồi tự `rotationEffect`.

## 10. Checklist cuối

1. `flutter pub get` → `flutter build ios --release` (exit 0).
2. `PlistBuddy` đúng version/build mới.
3. `devicectl device install app` → `devicectl device info apps` thấy đúng version.
4. `devicectl device process launch` không còn error 3 (nếu còn → user trust lại).
5. Không còn process `flutter/xcodebuild/devicectl` treo.
