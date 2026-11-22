---
name: wp-test-verify
description: >
  Kiểm tra website WordPress duyvo26.com sau khi sửa: verify HTTP status, header cache, code block,
  nút Copy, thumbnail, không lỗi PHP/console — chạy hoàn toàn bằng CLI, KHÔNG chụp ảnh màn hình.
  Chỉ chụp ảnh khi người dùng yêu cầu rõ ràng. Dùng khi cần xác nhận một thay đổi đã lên đúng,
  kiểm tra sau khi deploy theme/plugin, hoặc rà soát site định kỳ.
  Từ khóa: test wordpress, verify, kiểm tra site, không chụp ảnh, cli test, playwright headless,
  smoke test, health check, duyvo26.
argument-hint: "[check|full] [url|path]"
metadata:
  author: duyvo26
  version: "1.0.0"
---

# Skill: Kiểm tra WordPress bằng CLI — KHÔNG chụp ảnh

> **Quy tắc đầu tiên: KHÔNG chụp ảnh màn hình trừ khi người dùng yêu cầu rõ ràng.**
> Mặc định chỉ dùng `curl`, `wp`, `grep`, và Playwright ở chế độ **trả về số liệu** (không `screenshot`).

---

## 0. Vì sao không chụp ảnh

Ảnh chụp tốn thời gian (5–15 giây/ảnh), không kiểm chứng được bằng máy, và dễ gây kết luận sai vì cache hoặc viewport. Số liệu từ DOM và HTTP header trả lời chính xác hơn: có bao nhiêu code block, nút Copy có tồn tại, HTTP trả về gì, thời gian phản hồi bao nhiêu.

Chỉ chụp khi:
- Người dùng nói rõ "chụp ảnh", "xem giao diện", "screenshot".
- Cần đánh giá thẩm mỹ mà số liệu không diễn tả được.
- Cần đối chiếu thiết kế với ảnh tham chiếu.

Ngay cả khi đó, chỉ chụp **số ít** trang đại diện, không chụp toàn bộ.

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

## 4. Kiểm tra WordPress bằng WP-CLI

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

## 5. Kiểm tra admin không lỗi fatal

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

## 7. Khi nào mới chụp ảnh

Chỉ khi người dùng yêu cầu. Khi đó:

1. Chỉ chụp trang đại diện (thường 1–3 ảnh).
2. Dùng `deviceScaleFactor: 2` cho mobile để chữ rõ.
3. Chụp xong **đọc ảnh** để kiểm tra thật, không chỉ lưu file.
4. Nếu ảnh cho thấy lỗi, sửa rồi chụp lại **một lần**, không lặp vô hạn.

```javascript
await page.screenshot({ path: '/tmp/verify.png' });
```
