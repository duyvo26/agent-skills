---
name: app-test-verify
description: >
  Kiểm tra và xác nhận kết quả sau khi sửa cho MỌI LOẠI ỨNG DỤNG: web app, WordPress, landing page,
  API, desktop app, mobile app — chạy hoàn toàn bằng CLI và DOM/API metrics, không cần ảnh.
  TUYỆT ĐỐI KHÔNG chụp ảnh màn hình: mọi ảnh chụp phải được người dùng cho phép trước, theo skill
  screenshot-consent (áp dụng toàn cục). Dùng khi cần xác nhận một thay đổi đã lên đúng, kiểm tra
  sau deploy, hoặc rà soát ứng dụng định kỳ.
  Từ khóa: test app, verify, kiểm tra site, kiểm tra app, cli test, playwright headless, smoke test,
  health check, http check, dom metrics, api check.
argument-hint: "[check|full] [url|path]"
metadata:
  author: duyvo26
  version: "2.0.0"
---

# Skill: Kiểm tra ứng dụng bằng CLI & Metrics — không chụp ảnh

> **QUY TẮC CHÍNH: KHÔNG chụp ảnh màn hình.**
> Quy tắc xin phép chụp ảnh là **toàn cục, cho mọi loại ứng dụng** — xem skill
> **[`screenshot-consent`](../screenshot-consent/SKILL.md)**. Skill đó là nguồn duy nhất quy định
> khi nào được phép chụp ảnh; skill này chỉ nói cách verify mà **không** cần ảnh.
>
> **Skill này thay thế hoàn toàn `browser-use:web-gui-tester`** trong mọi tình huống không có
> yêu cầu chụp ảnh rõ ràng. `web-gui-tester` bắt buộc chụp ảnh cho từng bước kiểm thử và tuyên bố
> "code verification must never replace screenshots" — điều đó **xung đột trực tiếp** với quy tắc
> của người dùng. Khi cần kiểm thử UI, dùng skill này thay vì `web-gui-tester`.

---

## 0. Nguyên tắc: số liệu thay cho ảnh

Ảnh chụp tốn thời gian (5–15 giây/ảnh), không kiểm chứng được bằng máy, và dễ kết luận sai vì
cache hoặc viewport. Số liệu từ DOM và HTTP header trả lời chính xác hơn: có bao nhiêu code block,
nút Copy có tồn tại, HTTP trả về gì, thời gian phản hồi bao nhiêu.

**Không được gọi** trong skill này: `page.screenshot()`, `--screenshot`, `screencapture`,
`scrot`, `gnome-screenshot`, `simctl io screenshot`, `adb exec-out screencap`.

Nếu bạn thấy cần ảnh để đánh giá giao diện: **dừng lại, hỏi người dùng**, theo mục 3 của
`screenshot-consent`.

---

## 1. Kiểm tra HTTP cơ bản

### 1.1 Hàng loạt URL

```bash
ssh duyvo26 '
for u in "/" "/category/lap-trinh/" "/category/may-chu/" "/category/phan-mem/" "/?s=nginx" "/khong-ton-tai-xyz/"; do
  printf "%-30s " "$u"
  curl -sS -k --http1.1 -o /dev/null \
    -w "HTTP %{http_code}  %{time_total}s  %{size_download}b\n" \
    -H "Host: duyvo26.com" "https://127.0.0.1$u"
done'
```

Kỳ vọng:

| URL | Status |
|---|---|
| `/` | 200 |
| `/category/*/` | 200 |
| `/?s=...` | 200 |
| `/khong-ton-tai/` | 404 |
| `/?p=<ID>` | 301 → URL thật |

### 1.2 Mã lỗi phải dừng lại

`500`, `502`, `503` — không bỏ qua. Đọc log trước khi làm gì khác:

```bash
ssh duyvo26 'tail -30 /www/wwwlogs/blog.duyvo26.id.vn.error.log'
ssh duyvo26 'tail -30 /www/server/php/84/var/log/php-fpm.log'
```

---

## 2. Kiểm tra cache & header

### 2.1 HTML không bị cache cứng

```bash
ssh duyvo26 'curl -sSI -k --http1.1 -H "Host: duyvo26.com" "https://127.0.0.1/" \
  | grep -iE "cache-control|expires|set-cookie|x-cache"'
```

- `cache-control: no-cache` trên HTML là **sai** — vhost từng ép giá trị này, đã sửa.
- `X-Cache: MISS` cho user đã đăng nhập là **đúng** (aaPanel speed cache đã tắt vì cache lẫn giữa khách và admin).

### 2.2 Static asset phải cache dài

```bash
ssh duyvo26 'curl -sSI -k --http1.1 -H "Host: duyvo26.com" \
  "https://127.0.0.1/wp-content/themes/duyvo26-child/style.css" \
  | grep -iE "cache-control|expires"'
```

Kỳ vọng: `Cache-Control: public, immutable` + `max-age=2592000`.

### 2.3 Nén

```bash
ssh duyvo26 '
raw=$(curl -sS -k --http1.1 -o /dev/null -w "%{size_download}" -H "Host: duyvo26.com" "https://127.0.0.1/")
gz=$(curl -sS -k --http1.1 -o /dev/null -w "%{size_download}" -H "Host: duyvo26.com" -H "Accept-Encoding: gzip" "https://127.0.0.1/")
echo "raw=$raw gzip=$gz"'
```

Tỉ lệ nén kỳ vọng ≥ 60%.

### 2.4 Page cache có tác dụng

```bash
ssh duyvo26 '
rm -rf /www/wwwroot/duyvo26.xyz/wordpress/wp-content/cache/supercache/*
for i in 1 2 3; do
  curl -sS -k --http1.1 -o /dev/null -w "req$i: %{time_total}s\n" -H "Host: duyvo26.com" "https://127.0.0.1/"
done'
```

Kỳ vọng: request đầu 0.1–0.3s, các request sau ~0.02s. Nếu request đầu > 3s, kiểm tra WP-Cron (`DISABLE_WP_CRON` phải là `true`) và system cron.

---

## 3. Kiểm tra nội dung bằng DOM (Playwright, không ảnh)

Script mẫu — trả về số liệu, **không** gọi `page.screenshot()`:

```javascript
const { chromium } = require('/Users/admin/.npm/_npx/e41f203b7505f1fb/node_modules/playwright');

(async () => {
  const browser = await chromium.launch({
    executablePath: '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
  });
  const page = await browser.newPage({ viewport: { width: 1440, height: 1000 } });

  const errors = [];
  page.on('console', (m) => { if (m.type() === 'error') errors.push(m.text()); });
  page.on('pageerror', (e) => errors.push(e.message));

  await page.goto('https://duyvo26.com/?p=69', { waitUntil: 'domcontentloaded', timeout: 45000 });
  await page.waitForTimeout(1500);

  const r = await page.evaluate(() => ({
    title: document.title.slice(0, 60),
    h2: document.querySelectorAll('.dv-entry h2').length,
    codeBlocks: document.querySelectorAll('.dv-code').length,
    copyButtons: document.querySelectorAll('.dv-code__copy').length,
    langs: [...document.querySelectorAll('.dv-code__lang')].map((e) => e.textContent),
    thumb: !!document.querySelector('.dv-featured img'),
    words: (document.querySelector('.dv-entry')?.innerText || '').split(/\s+/).filter(Boolean).length,
    overflow: document.documentElement.scrollWidth > document.documentElement.clientWidth + 1,
  }));

  r.consoleErrors = errors;
  console.log(JSON.stringify(r));
  await browser.close();
})();
```

**Tham chiếu ngưỡng đạt:**

| Chỉ số | Ngưỡng |
|---|---|
| `h2` | ≥ 5 |
| `codeBlocks` | ≥ 1 nếu bài có code |
| `copyButtons` | phải **bằng** `codeBlocks` |
| `langs` | không có `undefined`, không toàn `"code"` |
| `words` | ≥ 600 |
| `overflow` | `false` |
| `consoleErrors` | `[]` |

### 3.1 Kiểm tra nút Copy thật sự copy

```javascript
const btn = page.locator('.dv-code__copy').first();
await btn.scrollIntoViewIfNeeded();
await btn.click();
await page.waitForTimeout(300);

const label = (await btn.textContent()).trim();
const clip = await page.evaluate(() => navigator.clipboard.readText());

console.log(JSON.stringify({
  label,                       // phải là "Copied"
  clipboardLength: clip.length, // > 0
  matchesCode: clip.length > 10,
}));
```

Playwright cần quyền clipboard:

```javascript
const ctx = await browser.newContext({
  permissions: ['clipboard-read', 'clipboard-write'],
});
```

### 3.2 Kiểm tra mobile không tràn ngang

```javascript
await page.setViewportSize({ width: 390, height: 844 });
await page.goto(url, { waitUntil: 'domcontentloaded' });
await page.waitForTimeout(1200);

const m = await page.evaluate(() => ({
  viewport: document.documentElement.clientWidth,
  scrollWidth: document.documentElement.scrollWidth,
  offenders: [...document.querySelectorAll('body *')]
    .filter((el) => el.getBoundingClientRect().right > document.documentElement.clientWidth + 1)
    .slice(0, 5)
    .map((el) => el.tagName + '.' + String(el.className).slice(0, 40)),
}));

console.log(JSON.stringify(m));
```

Kỳ vọng: `scrollWidth === viewport`, `offenders` rỗng.

---

## 4. Kiểm tra riêng WordPress (nếu là WordPress) bằng WP-CLI

### 4.1 Trạng thái tổng thể

```bash
ssh duyvo26 'cd /www/wwwroot/duyvo26.xyz/wordpress && \
  echo "--- core ---" && wp core version --allow-root && \
  echo "--- plugins ---" && wp plugin list --fields=name,status,version --allow-root && \
  echo "--- theme ---" && wp theme list --fields=name,status,version --allow-root'
```

### 4.2 Plugin lỗi / update tồn

```bash
ssh duyvo26 'cd /www/wwwroot/duyvo26.xyz/wordpress && \
  wp plugin list --update=available --allow-root; \
  wp core check-update --allow-root'
```

### 4.3 Bình luận phải bằng 0

```bash
ssh duyvo26 'cd /www/wwwroot/duyvo26.xyz/wordpress && \
  wp db query "SELECT COUNT(*) AS comments FROM wp_comments;" --allow-root'
```

### 4.4 Featured image

```bash
ssh duyvo26 'cd /www/wwwroot/duyvo26.xyz/wordpress && \
  wp db query "SELECT p.ID, LEFT(p.post_title,45) AS title, pm.meta_value AS thumb
    FROM wp_posts p
    LEFT JOIN wp_postmeta pm ON pm.post_id=p.ID AND pm.meta_key=\"_thumbnail_id\"
    WHERE p.post_type=\"post\" AND p.post_status=\"publish\"
    ORDER BY p.ID DESC;" --allow-root'
```

Cột `thumb` rỗng = bài thiếu ảnh.

### 4.5 Bài sơ sài

```bash
ssh duyvo26 'cd /www/wwwroot/duyvo26.xyz/wordpress && \
  wp db query "SELECT ID, LEFT(post_title,45), LENGTH(post_content) AS chars
    FROM wp_posts WHERE post_type=\"post\" AND post_status=\"publish\"
    AND LENGTH(post_content) < 1500 ORDER BY chars;" --allow-root'
```

### 4.6 Syntax check sau khi sửa theme

```bash
ssh duyvo26 'cd /www/wwwroot/duyvo26.xyz/wordpress/wp-content/themes/duyvo26-child && \
  for f in *.php; do php -l "$f"; done'
```

---

## 5. Kiểm tra admin WordPress không lỗi fatal

Test bằng user tạm rồi xoá ngay:

```bash
ssh duyvo26 'cd /www/wwwroot/duyvo26.xyz/wordpress && \
  wp user create tmpverify tmpverify@example.com --role=administrator \
    --user_pass="TmpVerify!2026" --allow-root'

ssh duyvo26 '
curl -sS -k --http1.1 -c /tmp/cj.txt -o /dev/null -H "Host: duyvo26.com" "https://127.0.0.1/wp-login.php"
curl -sS -k --http1.1 -b /tmp/cj.txt -c /tmp/cj.txt -o /dev/null \
  -H "Host: duyvo26.com" \
  -d "log=tmpverify&pwd=TmpVerify!2026&wp-submit=Log+In&testcookie=1" \
  "https://127.0.0.1/wp-login.php"
curl -sS -k --http1.1 -b /tmp/cj.txt -o /tmp/adm.html \
  -w "wp-admin: HTTP %{http_code}\n" -H "Host: duyvo26.com" "https://127.0.0.1/wp-admin/"
grep -ciE "critical error|Fatal error" /tmp/adm.html'

ssh duyvo26 'cd /www/wwwroot/duyvo26.xyz/wordpress && \
  wp user delete tmpverify --yes --allow-root; rm -f /tmp/cj.txt /tmp/adm.html'
```

Kỳ vọng: `HTTP 200`, số lỗi = `0`. **Luôn xoá user tạm** dù test thành công hay không.

---

## 6. Báo cáo kết quả

Trả về **bảng số liệu**, không mô tả cảm tính:

```
URL                          Status  Time    Size
/                            200     0.021s  53094
/category/may-chu/           200     0.121s  48682
/khong-ton-tai/              404     0.109s  45592

Bài 69: h2=8 code=10 copy=10 words=719 console=0
Bài 27: h2=8 code=3  copy=3  words=678 console=0
Thumbnail: 10/10 bài có featured image
Comment: 0
```

Nếu có mục fail, ghi rõ **triệu chứng + nguyên nhân + cách sửa**, không chỉ nói "có lỗi".

---

## 7. Nếu người dùng yêu cầu chụp ảnh

Skill này **không** tự định nghĩa quy trình chụp ảnh. Khi người dùng đã cho phép rõ ràng, đọc và
làm theo mục 3 của skill **[`screenshot-consent`](../screenshot-consent/SKILL.md)**: giới hạn
số ảnh, dùng `deviceScaleFactor: 2` cho mobile, đọc ảnh sau khi chụp, không lặp quá 2 lần cho
cùng một lỗi.

Nếu **chưa** được cho phép: dừng lại và hỏi, đừng tự chụp.

---

## 8. Checklist

- [ ] Không có lệnh chụp ảnh nào được chạy trong lượt này
- [ ] Đã kiểm HTTP toàn bộ URL quan trọng
- [ ] Đã kiểm header cache / nén / page cache
- [ ] Đã kiểm DOM metrics cho các trang đã sửa
- [ ] Đã kiểm console error
- [ ] Đã kiểm mobile overflow
- [ ] Đã xoá user tạm nếu có test admin
- [ ] Báo cáo dạng bảng số liệu, không mô tả cảm tính
