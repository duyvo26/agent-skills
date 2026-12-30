---
name: web-vr-gui
description: "Hướng dẫn thiết kế và code GUI VR cho web (Cardboard / stereo side-by-side) bằng Three.js + React Three Fiber: viewport vuông bo góc kiểu Cardboard, barrel pre-distortion + chromatic aberration, căn tâm 2 mắt theo khoảng cách thấu kính, nền đen, GUI loading/menu/hướng dẫn tối ưu cho kính VR, camera eye-level theo kích thước phòng, WebView app + gyro native/bridge, Service Worker cache model, đo/test trên máy thật qua CDP. Actions: design, implement, review, fix, debug, optimize. Keywords: VR web, WebXR, Cardboard, stereo, side-by-side, split screen, barrel distortion, lens distortion, chromatic aberration, vignette, viewport kinh, loading VR, VR GUI, VR menu, billboard panel, R3F, three.js, WebGLRenderTarget, eye height, gyroscope, WebView, react-native-webview, deviceorientation, injectJavaScript, service worker cache model"
argument-hint: "[design|implement|review|debug|loading|stereo]"
metadata:
  author: duyvo26
  version: "1.0.0"
---

# Skill: Web VR GUI — Thiết kế & Code giao diện VR cho web

## Khi nào dùng
- Làm màn hình / route `/vr` cho website (Three.js, React Three Fiber, three-stdlib, Three.js thuần).
- Làm hoặc sửa GUI VR: trang loading, overlay loading, menu chọn phòng, bảng hướng dẫn, HUD,
  popup hiện vật, nút điều khiển, thông báo lỗi/idle.
- Thêm kính lăng kính (Cardboard/Google Cardboard): stereo side-by-side, distortion, mask, căn tâm.
- Nhúng web VR vào app WebView (React Native / Expo) và xử lý gyro, cache model, giới hạn truy cập.

## 1. Kiến trúc chuẩn cho web VR

- **Canvas 3D** nằm trong domain viewer/vr, không trộn với DOM admin. DOM UI (nút thoát, loading
  overlay, lỗi) đặt ngoài `<Canvas>`; UI trong không gian 3D dùng `@react-three/drei` (`Billboard`,
  `Text`).
- **Route /vr** bọc guard riêng nếu chỉ app được mở (xem mục 9). Mặc định ngôn ngữ VR nên là
  **tiếng Anh** (key localStorage riêng `vr_lang`, fallback `'en'`; switcher VI/EN lưu key này;
  đổi ngôn ngữ trước khi fetch tour để tránh double fetch).
- **Hai chế độ màn hình**:
  - Landing / màn hình chờ: dark glass card, nút Start.
  - Trong VR: `Canvas` full-screen, `frameloop="always"`, camera FOV rộng, 2 viewport stereo.

## 2. Viewport stereo kiểu Cardboard (đúng & tối ưu)

- **Dùng viewport VUÔNG BO GÓC (rounded rectangle), KHÔNG dùng hình tròn.** Google Cardboard SDK
  dùng viewport chữ nhật/vuông cho từng mắt và barrel distortion; mask tròn vừa lãng phí ~21%
  pixel GPU vừa làm FOV hẹp, cảm giác không gian bí. Hình tròn chỉ là cảm giác miệng kính.
- **Hai mắt phải đối xứng qua tâm màn hình** — đây là lỗi hay gặp nhất khiến đeo kính thấy tâm
  bị chia 2:
  - `EYE_CENTER_SEP ~ 0.41` chiều rộng màn hình (khoảng cách 2 tâm thấu kính Cardboard ~62-64mm
    trên điện thoại landscape ~152-156mm).
  - `VIEW_W_FRAC = 0.3975`; padding 2 bên bằng nhau:
    `PAD_SIDE = (1 - EYE_CENTER_SEP - VIEW_W_FRAC) / 2` (~0.096).
  - `leftX = w * PAD_LEFT`; `rightX = w * (1 - PAD_RIGHT - VIEW_W_FRAC)`.
  - Tuyệt đối không đặt padding trái/phải lệch nhau (vd 8% / 5%) — tâm 2 mắt lệch → ảnh đôi.
- Viewport vuông: `viewW = floor(w * VIEW_W_FRAC)`, `viewH = min(viewW, h)`, `viewY = (h-viewH)/2`.
- **Nền canvas + viền ngoài = ĐEN TUYỆT ĐỐI** (`bg-black`, scene background `#000000`,
  `gl.setClearColor(0x000000,1)`); tránh nền xám/trắng `#f0f2f5` quanh 2 khung trong VR.
- Overlay DOM (crosshair, divider) tính theo cùng công thức viewport để khớp 3D:
  `leftPct = (PAD_LEFT + VIEW_W_FRAC/2) * 100`, `rightPct = (1 - PAD_RIGHT - VIEW_W_FRAC/2) * 100`,
  `dividerPct = (0.5 + (PAD_LEFT - PAD_RIGHT)/2) * 100`.

## 3. Barrel pre-distortion (bù méo thấu kính) — pipeline chuẩn

```
per frame:
  camera.aspect = viewW / viewH; stereoCamera.update(camera)
  render eye L -> WebGLRenderTarget L (HalfFloat, MSAA samples 2-4)
  render eye R -> WebGLRenderTarget R
  setRenderTarget(null); clear full canvas black
  scissor + viewport eye L -> draw fullscreen quad với shader warp(rtL, cfgL)
  scissor + viewport eye R -> draw fullscreen quad với shader warp(rtR, cfgR)
  restore viewport/scissor
```

- Render target **HDR HalfFloat** để giữ tone mapping/color đúng; shader post pass kết thúc bằng
  `#include <tonemapping_fragment>` + `#include <colorspace_fragment>` (vì render vào RT là linear).
- Shader Brown-Conrady:
  - `fG = 1 + k1*r2 + k2*r2*r2`, lệch kênh `k1 ± chroma` cho R/B (chromatic aberration).
  - `uv = p * f * fit * 0.5 + 0.5` với `fit = 1 / (1 + k1 + k2)` để ảnh không tràn texture ở mép.
  - Vignette: `col *= 1 - vignette * smoothstep(0.55, 1.05, length(p))`.
  - Mask **khung vuông bo góc** bằng SDF rounded-box trong `p ∈ [-1,1]`:
    `q = abs(p) - (1 - cornerRadius)`,
    `boxD = length(max(q,0)) + min(max(q.x,q.y),0) - cornerRadius`,
    `mask = 1 - smoothstep(-0.012, 0.012, boxD)`. Preset `cornerRadius ~ 0.12-0.18`.
  - Kiểm `valid` từng kênh màu trước khi `texture2D` để tránh kéo màu ngoài biên (clamp smear).
- **Thông số khuyến nghị** (đã test WebView Android ~47fps): `k1=0.12, k2=0.045, chroma=0.006,
  vignette=0.28, cornerRadius=0.18`; cho phép override không cần build lại bằng
  `localStorage.vr_lens_config = {k1, k2, chroma, vignette, cornerRadius, quality, enabled}`.
- **FOV hiệu dụng bị `fit` thu hẹp**: muốn không gian rộng phải tăng FOV camera
  (`fov = 95` → hiệu dụng ~86°) — FOV 75 + fit 0.858 chỉ còn ~67°, cảm giác hộp hẹp.
- `StereoCamera.eyeSep = 0.064` (world unit = m); nếu scene scale khác chuẩn thì giảm/tăng để
  không đau mắt; kiểm với vật ở gần.
- Cache uniform/RT; chỉ resize RT khi viewport đổi; dispose RT/material/geometry khi unmount.

## 4. Camera & không gian trong VR

- Truyền đủ `spawnX/spawnY/spawnZ` vào bộ điều khiển đi bộ; thiếu x/z sẽ reset camera về (0,0).
- **Eye height theo kích thước phòng**, không tin mù `spawn_position_y` trong DB:
  - `Scene3D` tính bounding box world (đã scale) → báo `{minY, maxY}` lên VR page.
  - Nếu `spawnY` thấp hơn ~36% chiều cao phòng → nâng lên ~42% chiều cao phòng (mắt người ~1.7m).
  - Cho override `localStorage.vr_eye_ratio` để tinh chỉnh trên máy thật.
- Collide distance theo `model_scale`; tránh raycast 3 hướng × toàn bộ mesh mỗi frame nếu tụt FPS
  (lọc mesh bounding radius, giảm tần suất).
- `CameraTracker` xử lý `spawn_rotation_y/x`; `DeviceOrientationControls` xoay bằng gyro.

## 5. GUI loading VR (đúng thứ tự, không "lỗi GUI")

- **Trang loading đầu vào** (`if (loading)` khi fetch tour): nền tối `#05070a`, aurora
  emerald/cyan nhẹ, grid mờ, logo/badge phát sáng + vòng lens ring/arc xoay, progress shimmer
  emerald→cyan, 3 dots. Chữ phải đọc được (`text-white/80`–`90`); tuyệt đối không dùng
  `bg-[#f0f2f5]` với `text-white/20` (mất chữ).
- **Overlay load model trong VR** (`ModelLoadingOverlay`):
  - Trước khi vào VR / khi đang tải lần đầu: full-screen theme tối, cùng ngôn ngữ hình ảnh với
    trang loading đầu (aurora + lens ring + progress).
  - Khi **đã ở trong VR (`vrActive`)**: KHÔNG hiện cửa sổ loading toàn màn hình đè stereo; thay
    bằng **spinner nhỏ trong từng viewport mắt** (% tiến trình) — tránh phá trải nghiệm kính.
  - Không vẽ khung skeleton kiểu "cửa sổ loading" trong VR; chỉ giữ skeleton cho TourViewer theme sáng.
  - Có lỗi → hiện overlay lỗi + nút Retry (kể cả khi đang VR).
- Giảm `blur-3xl`/`backdrop-blur` nặng trên mobile WebView; dùng radial-gradient/glow nhẹ.
- Loading text/rỗng lỗi trong app WebView cũng phải tiếng Anh (`Loading VR…`, `Unable to load VR`,
  `Retry`...) — đừng để lẫn chuỗi tiếng Việt không dấu.
- `LoadingBridge`/`PreloadBridge`: preload model trước để overlay có tiến trình thật; cap 95% đến
  khi frame đầu render xong; cảnh báo "mạng chậm" sau 6s không tiến triển; timeout tuỳ model.

## 6. GUI 3D trong VR (menu, hướng dẫn, HUD)

- **Panel 3D dùng `Billboard`** (world-locked ở lần đầu vào), không dính sát mép màn hình:
  - `dist = max(cameraDistance * 0.95, 3.2)` theo hướng nhìn;
  - `pos.y = camera.y - cameraDistance * 0.22` (không dùng 0.35 như cũ — mép dưới panel sát đáy
    viewport, cảm giác dính màn hình).
  - Kiểm margin: panel width/height so với nửa viewport tại `dist` (`half ≈ dist * tan(fov/2) * fit`).
- Font/scale đủ lớn cho 2 mắt; màu active rõ (cyan/trắng), inactive mờ; i18n cập nhật khi đổi ngôn ngữ.
- Crosshair / divider DOM căn theo viewport từng mắt (mục 2).
- Overlay idle (30s không xoay), overlay mất kết nối tay cầm: nền đen, chữ rõ; khi vrIdle tắt ngay
  khi có device move hoặc gamepad input.
- Nút/gamepad: hiển thị gợi ý phím dạng badge nhỏ; không bắt buộc gamepad mới vào VR.
- Trang bị nút Back/Exit dễ thấy nhưng không che crosshair/divider.

## 7. WebView app (Expo/React Native WebView) — bẫy hay gặp

- **Gyro: WebView Android có thể phát `deviceorientation` native**, nhưng probe lúc load có thể
  đếm 0 → đừng bật sensor bridge (expo-sensors inject 60Hz) song song. Khi thấy native event:
  `window.__vtNativeActive = true`, bỏ qua synthetic event, gửi `native-gyro` về RN để
  `stopSensorBridge()` + `setGyroMode('native')`. Hai nguồn lệch nhau ~180° → chớp/gật mỗi frame.
- **Tránh re-render WebView khi sensor đổi**: `memo(WebView)`, `source` object cố định, callback
  `useCallback`; readout cảm biến ghi `ref`, không `setState` mỗi 500ms (HUD tách component riêng).
- `androidLayerType="hardware"` + `hardwareAccelerated=true`; cố định `scrollEnabled=false`,
  `overScrollMode="never"`, `setSupportMultipleWindows={false}`.
- **Cache model trong app**: Service Worker (`/sw.js`, Cache Storage) cache
  `/api/v1/public/{models,textures,thumbnails,exhibits,audio,panoramas}/` theo
  **stale-while-revalidate** (`fetch(req,{cache:'no-cache'})` revalidate ngầm), giới hạn LRU
  (~180MB, xoá về 70%), không cache HTML/JS/API động/request Range; đăng ký khi
  `import.meta.env.PROD && 'serviceWorker' in navigator`.
- Header app chính: `source.headers` gửi `X-VR-Client: mobie-app`; server (vite preview middleware /
  nginx) check header → 403 nếu thiếu, set cookie `vr_client=1`; cho phép reload bằng cookie
  (WebView reload có thể mất custom header); frontend bọc route `/vr` bằng guard cookie; khi đã
  trong VR đừng để lỗi `location.reload()` mất header bị chặn oan.
- Domain lock trong `onShouldStartLoadWithRequest`; link ngoài mở trình duyệt ngoài.
- `onRenderProcessGone`: overlay lỗi + Retry (WebView crash/thiếu RAM).
- HUD debug góc trên trái: gyro mode, probe native, event counts, jsErr; tự ẩn sau 15s, chạm bật lại,
  nhấn giữ reload. Có thể dùng `webviewDebuggingEnabled` + CDP để đo.

## 8. Hiệu năng & chất lượng hình ảnh VR

- `dpr` cap ~2.5 (mobile dpr 2.75) thay vì 2; bù lại giảm MSAA RT xuống 2; đo FPS bằng
  `requestAnimationFrame` ~45-60fps trên máy thật.
- Anisotropic filtering tối đa (cap 8) cho texture scene (sàn/tường nhìn chéo đỡ mờ).
- Texture/model cache (mục 7) + preload theo phòng; tránh preload toàn bộ 4 phòng/88 hiện vật một lần.
- Loại bỏ re-render React trong vòng render 3D; dùng `useRef` cho giá trị thay đổi mỗi frame.
- Kiểm tra FPS thật bằng CDP; nếu tụt, giảm `quality` RT, `dpr` cap, MSAA samples trước khi bỏ distortion.

## 9. Test/debug VR trên máy thật

- ADB wireless: `adb connect ip:port`; cài APK; `adb shell pidof <pkg>` → forward
  `localabstract:webview_devtools_remote_<pid>` → mở CDP `Runtime.evaluate`:
  - `navigator.serviceWorker.controller`, `caches.keys()`, `navigator.storage.estimate()`
  - đếm `deviceorientation` native vs `e.__vtSynthetic`, `window.__vtNativeActive`
  - remove `localStorage.vr_lang` để test default English
  - đo FPS bằng rAF; đọc `document.body.innerText` để kiểm tra ngôn ngữ/overlay.
- `screenrecord` + `ffmpeg` scale gray để đo luminance các frame (phát hiện flash trắng/đen); hoặc
  so sánh frame trước/sau khi đổi viewport.
- `uiautomator dump` + `logcat | grep -iE "chromium|webview|crash|vit3d"`.
- Test với kính thật: quan sát tâm 2 ảnh hội tụ ở giữa, không chia 2, không dính mép, không mỏi mắt;
  test chuyển phòng, loading, lỗi mạng, reload, app mới cài/đã dùng lâu (cache).

## 10. Anti-pattern (tránh)

| Sai | Hậu quả | Đúng |
|---|---|---|
| Padding trái/phải lệch (8% / 5%) | Tâm 2 mắt lệch → đeo kính thấy chia 2 | Đối xứng qua tâm, `EYE_CENTER_SEP` theo kính |
| Mask tròn cho viewport | Mất góc, FOV hẹp, tốn pixel GPU | Vuông bo góc + barrel distortion |
| Nền VR xám/trắng | Lóa, mất cảm giác đắm chìm | Nền đen tuyệt đối |
| FOV 75 + fit 0.858 không bù | Không gian hẹp, bí | Nâng FOV camera (~95°) |
| Overlay loading toàn màn khi đang VR | Che stereo, phá trải nghiệm | Spinner nhỏ mỗi mắt khi vrActive |
| Chữ trắng trên nền sáng | Vô hình | Contrast đủ, kiểm tra bằng ảnh chụp thật |
| Native + synthetic gyro cùng bắn | Camera đảo 180° mỗi frame → chớp/gật | Chỉ 1 nguồn, native ưu tiên |
| `setState` theo sensor 60Hz | Re-render WebView chớp | Ref + memo WebView |
| Panel 3D sát đáy viewport | Cảm giác dính màn hình | Nâng `-0.22*dist`, đẩy xa 0.95*dist |
| Reload WebView mất header bị 403 | App hỏng sau reload | Cho phép cookie hợp lệ như header |
