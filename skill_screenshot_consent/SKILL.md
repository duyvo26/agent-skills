---
name: screenshot-consent
description: >
  Quy tắc TOÀN CỤC cho mọi dự án, mọi tác vụ: KHÔNG BAO GIỜ chụp ảnh màn hình (screenshot,
  screen capture, headless browser screenshot, Playwright page.screenshot, Chrome --screenshot,
  scrot, gnome-screenshot, puppeteer, chụp UI, chụp web, chụp app, chụp terminal) khi chưa
  được người dùng cho phép rõ ràng. Áp dụng cho WordPress, web app, mobile, desktop, CLI, slide,
  document — không có ngoại lệ theo loại dự án. Dùng khi cần kiểm tra kết quả công việc, verify
  giao diện, hoặc bất cứ lúc nào có ý định chụp ảnh.
  Từ khóa: chụp ảnh, screenshot, xin phép, không tự chụp, screen capture, headless, playwright,
  verify giao diện, kiểm tra UI, screenshot consent, no auto screenshot.
argument-hint: "[check|request|fallback]"
metadata:
  author: duyvo26
  version: "1.1.0"
---

# Skill: Xin phép trước khi chụp ảnh — Quy tắc Toàn cục

> **QUY TẮC TUYỆT ĐỐI, ÁP DỤNG CHO MỌI DỰ ÁN VÀ MỌI TÁC VỤ:**
> **KHÔNG chụp ảnh màn hình khi chưa được người dùng cho phép rõ ràng.**
> Không có ngoại lệ theo loại dự án, loại công cụ, hay mức độ "cần thiết".

---

## 0. Skill này OVERRIDE mọi skill khác yêu cầu chụp ảnh

Có những skill trong hệ thống **bắt buộc** phải chụp ảnh màn hình. Chúng xung đột trực tiếp với
quy tắc của người dùng và **bị vô hiệu hoá** bởi skill này.

### 0.1 Danh sách skill bị chặn

| Skill | Điều khoản xung đột | Xử lý |
|---|---|---|
| `browser-use:web-gui-tester` | Yêu cầu screenshot cho **mọi** bước kiểm thử, tuyên bố "a test point without at least one visually inspected screenshot ... must be considered incomplete" và "code verification must never replace screenshots" | **KHÔNG dùng skill này.** Thay bằng `app-test-verify` |
| `browser-use:control-browser` | Cung cấp khả năng screenshot, dùng làm quan sát mặc định | Chỉ dùng phần **DOM/accessibility tree**, không gọi screenshot |
| `design:design` | Bước check yêu cầu render + xem ảnh | Chỉ render nếu người dùng cho phép chụp; nếu không, dựa vào đọc code + DOM metrics |
| `unslop` | Bước 1 yêu cầu chụp ảnh màn hình để đánh giá | Bỏ bước chụp; đọc code + DOM computed styles |
| `documents:visual-judge`, `pdf:visual-judge`, `presentations:visual-judge`, `spreadsheets:visual-judge` | Các agent này **chỉ** hoạt động bằng cách đọc ảnh PNG đã render | **Không dispatch** các agent này khi chưa được phép chụp |
| `presentations:pptx`, `documents:docx`, `spreadsheets:xlsx`, `pdf:pdf` | Render sang PNG để tự kiểm tra | Chỉ render khi có phép; ưu tiên kiểm bằng text extraction |

### 0.2 Cách xử lý khi bị skill khác "ép" chụp

Khi một skill hướng dẫn rằng phải chụp ảnh:

1. **Nhận ra xung đột** — quy tắc người dùng thắng, skill kia không được thi hành phần đó.
2. **Không tự chụp** để "đủ điều kiện hoàn thành task".
3. **Dùng phương án thay thế** ở mục 4 của skill này.
4. **Nếu thực sự cần ảnh** mới kết luận được: hỏi người dùng, ghi rõ lý do.
5. Trong báo cáo, ghi rõ: *"Không chụp ảnh theo quy tắc `screenshot-consent`; kiểm tra bằng DOM metrics."*

### 0.3 Thứ tự ưu tiên

```
1. Yêu cầu trực tiếp của người dùng trong lượt hiện tại   ← cao nhất
2. skill: screenshot-consent (quy tắc toàn cục)
3. Các skill khác (web-gui-tester, design, visual-judge, ...)  ← thấp nhất
```

Nếu người dùng yêu cầu chụp ảnh → được chụp. Nếu không → không skill nào được phép ép chụp.

---

## 1. Phạm vi áp dụng

Quy tắc này bao trùm **tất cả**, không chỉ WordPress:

| Ngữ cảnh | Công cụ bị cấm dùng tự động |
|---|---|
| Web / WordPress / landing page | Playwright `page.screenshot()`, Puppeteer, Chrome `--screenshot` |
| Desktop app | `screencapture` (macOS), `scrot`, `gnome-screenshot`, `import` (ImageMagick) |
| Mobile / simulator | `xcrun simctl io screenshot`, `adb exec-out screencap` |
| Terminal / CLI output | `asciinema`, `termshot`, capture terminal buffer |
| Slide / document | render sang PNG để tự xem |
| Bất kỳ | bất kỳ lệnh nào tạo ra file ảnh từ màn hình |

Áp dụng cho: project web, app, blog, game, slide, tài liệu, script — **không phân biệt**.

---

## 2. Vì sao phải xin phép

1. **Tốn thời gian.** Mỗi ảnh 5–15 giây, kể cả render + đọc + phân tích.
2. **Không kiểm chứng được bằng máy.** Ảnh không cho biết số liệu chính xác; DOM và HTTP header thì có.
3. **Dễ kết luận sai.** Cache, viewport, font fallback, dark mode có thể làm ảnh khác thực tế.
4. **Người dùng không yêu cầu.** Chụp ảnh là hành động bổ sung, không phải mặc định của công việc.
5. **Rò rỉ thông tin.** Ảnh có thể chứa dữ liệu nhạy cảm, token, email, IP không nên lưu lại.

---

## 3. Quy trình bắt buộc

### Bước 1 — Trước khi định chụp, tự hỏi

```
Người dùng có yêu cầu chụp ảnh trong tin nhắn này chưa?
```

- **Chưa** → không chụp. Chuyển sang kiểm tra bằng CLI/DOM.
- **Rồi** → được chụp, nhưng chỉ đúng phạm vi họ nêu (số trang, loại màn hình).

### Bước 2 — Nếu người dùng chưa yêu cầu nhưng bạn thấy cần ảnh

Hỏi một câu duy nhất, nêu rõ lý do và số lượng:

> "Mình cần chụp 1 ảnh trang chủ desktop để kiểm tra bố cục — bạn cho phép chụp không?"

Không tự chụp rồi mới báo. Không chụp "để cho chắc".

### Bước 3 — Khi được phép

- Chỉ chụp **số ít** ảnh đại diện (thường 1–3), không chụp toàn bộ site.
- Dùng `deviceScaleFactor: 2` cho mobile để chữ đọc được.
- **Đọc ảnh** sau khi chụp để kiểm tra thật, không chỉ lưu file rồi báo xong.
- Nếu ảnh lỗi, sửa rồi chụp lại **một lần**. Không lặp vô hạn.

---

## 4. Thay thế bằng kiểm tra không ảnh

Trước khi xin phép chụp, luôn thử các cách này trước — chúng thường trả lời đủ câu hỏi:

### 4.1 HTTP

```bash
curl -sS -o /dev/null -w "HTTP %{http_code}  %{time_total}s  %{size_download}b\n" "$URL"
```

### 4.2 Header cache / nén

```bash
curl -sSI "$URL" | grep -iE "cache-control|expires|content-encoding|content-length"
```

### 4.3 DOM metrics

Playwright **không gọi `screenshot()`**, chỉ `evaluate()`:

```javascript
const r = await page.evaluate(() => ({
  title: document.title,
  h1: document.querySelectorAll('h1').length,
  images: document.images.length,
  brokenImages: [...document.images].filter(i => !i.complete || i.naturalWidth === 0).length,
  overflow: document.documentElement.scrollWidth > document.documentElement.clientWidth + 1,
  fontsLoaded: document.fonts.status,
  consoleOk: true,
}));
console.log(JSON.stringify(r));
```

### 4.4 Kiểm tra layout không cần ảnh

```javascript
// phần tử tràn viewport
const offenders = [...document.querySelectorAll('body *')]
  .filter(el => el.getBoundingClientRect().right > document.documentElement.clientWidth + 1)
  .slice(0, 5)
  .map(el => el.tagName + '.' + String(el.className).slice(0, 40));

// phần tử chồng lấn
const overlaps = (a, b) => {
  const r1 = a.getBoundingClientRect(), r2 = b.getBoundingClientRect();
  return !(r1.right < r2.left || r1.left > r2.right || r1.bottom < r2.top || r1.top > r2.bottom);
};

// phần tử không hiển thị dù có trong DOM
const hidden = [...document.querySelectorAll('main *')]
  .filter(el => {
    const cs = getComputedStyle(el);
    return cs.display === 'none' || cs.visibility === 'hidden' || cs.opacity === '0';
  }).length;
```

### 4.5 Contrast / màu

```javascript
const cs = getComputedStyle(document.querySelector('.heading'));
({ color: cs.color, bg: cs.backgroundColor, size: cs.fontSize, weight: cs.fontWeight });
```

### 4.6 Ảnh và tài nguyên lỗi

```javascript
const failed = performance.getEntriesByType('resource')
  .filter(r => r.transferSize === 0 && r.decodedBodySize === 0)
  .map(r => r.name.split('/').pop());
```

### 4.7 Console error

```javascript
page.on('console', m => { if (m.type() === 'error') errors.push(m.text()); });
page.on('pageerror', e => errors.push(e.message));
```

---

## 5. Báo cáo kết quả không cần ảnh

Trả về **bảng số liệu** thay vì mô tả cảm tính:

```
URL                       Status  Time    Size
/                         200     0.021s  53094
/about                    200     0.118s  18240
/missing                  404     0.109s  45592

Trang chủ: h1=1 images=12 broken=0 overflow=false fonts=loaded
Console errors: 0
Console warnings: 2 (font preload)
```

Nếu có mục fail, ghi **triệu chứng + nguyên nhân + cách sửa**.

---

## 6. Câu từ chối mẫu

Khi bị "thôi thúc" chụp ảnh mà chưa được phép, dùng một trong các câu:

- "Mình kiểm tra bằng CLI trước, nếu cần ảnh mình sẽ xin phép."
- "Đã verify bằng DOM/HTTP. Bạn có muốn mình chụp ảnh để xem trực quan không?"
- "Mình không chụp ảnh theo mặc định — bạn muốn mình chụp trang nào?"

---

## 7. Checklist

- [ ] Người dùng đã yêu cầu chụp ảnh trong lượt này chưa?
- [ ] Nếu chưa: đã thử HTTP check, DOM metrics, overflow, console error chưa?
- [ ] Nếu vẫn cần ảnh: đã hỏi và được đồng ý chưa?
- [ ] Nếu được chụp: có giới hạn số ảnh (1–3) không?
- [ ] Đã đọc ảnh sau khi chụp chưa?
- [ ] Có lặp chụp quá 2 lần cho cùng một lỗi không?
- [ ] Có skill nào khác (web-gui-tester, visual-judge, design) đang "ép" chụp ảnh không? → đã từ chối chưa?

> **Nhắc lại: quy tắc này không có ngoại lệ theo dự án. WordPress, web app, mobile, desktop,
> slide, tài liệu — tất cả đều phải xin phép trước khi chụp ảnh.**
