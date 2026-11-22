---
name: wp-post-with-images
description: >
  Viết và đăng bài lên WordPress duyvo26.com: chuẩn nội dung kỹ thuật, chèn code block có nút Copy,
  tìm ảnh minh hoạ bằng DuckDuckGo Images theo chủ đề bài, lọc ảnh rác/watermark, chuẩn hoá 16:9
  và gán làm featured image qua WP-CLI. Dùng khi cần viết bài mới, viết lại bài sơ sài, thêm ảnh
  cho bài chưa có thumbnail, hoặc sửa định dạng code trong bài.
  Từ khóa: đăng bài wordpress, viết bài, tìm ảnh, thumbnail, featured image, duckduckgo images,
  code block, copy button, wp-cli, duyvo26, blog kỹ thuật.
argument-hint: "[write|thumbnail|code] [post-id|slug]"
metadata:
  author: duyvo26
  version: "1.0.0"
---

# Skill: Viết bài & Tìm ảnh cho WordPress (duyvo26.com)

> **DỪNG LẠI. ĐỌC TOÀN BỘ TÀI LIỆU NÀY TRƯỚC KHI THỰC HIỆN.**
> Skill này chuẩn hoá 3 việc: **① Viết/viết lại nội dung bài** — **② Tìm ảnh theo chủ đề** — **③ Định dạng code block**.
>
> **Lưu ý về chụp ảnh:** skill này chỉ nói về **tìm ảnh minh hoạ** từ Internet. Việc **chụp ảnh màn hình**
> do skill toàn cục [`screenshot-consent`](../screenshot-consent/SKILL.md) quản lý — luôn phải xin phép trước.

---

## 0. Bối cảnh hạ tầng (đã xác lập)

| Thành phần | Giá trị |
|---|---|
| SSH | `ssh duyvo26` (đã cấu hình key trong `~/.ssh/config`) |
| Web root | `/www/wwwroot/duyvo26.xyz/wordpress` |
| Theme | child theme `duyvo26-child` (template: generatepress) |
| Page cache | WP Super Cache — **phải xoá sau mỗi lần sửa bài** |
| WP-CLI | `/usr/local/bin/wp`, luôn dùng `--allow-root` |
| PHP-FPM | `/etc/init.d/php-fpm-84 restart` khi cần |
| DB | user `duyvo26_wp`, DB `duyvo26_wp`, prefix `wp_` |

**Quy tắc bắt buộc:** backup DB trước mọi thao tác ghi hàng loạt.

```bash
ssh duyvo26 'cd /www/wwwroot/duyvo26.xyz/wordpress && \
  wp db export /www/backup/manual-edit-$(date +%Y%m%d_%H%M%S).sql --allow-root'
```

---

## 1. Chuẩn nội dung bài viết

### 1.1 Độ dài & cấu trúc

Một bài kỹ thuật đạt chuẩn cần **≥ 600 từ** và **≥ 5 thẻ `<h2>`**. Bài dưới 1500 ký tự HTML được coi là **sơ sài, phải viết lại**.

Cấu trúc chuẩn:

```
<p>Mở bài 2–4 câu: bài này giải quyết vấn đề gì, cho ai.</p>

<h2>Yêu cầu trước khi làm</h2>
<ul> điều kiện, công cụ, cảnh báo </ul>

<h2>Bước 1..N: từng bước thao tác</h2>
<p>giải thích ngắn</p>
<pre><code class="language-bash">lệnh</code></pre>
<p>kết quả mong đợi / cách kiểm tra</p>

<h2>Sự cố thường gặp</h2>
<h3>Triệu chứng</h3>
<p>nguyên nhân + cách sửa + lệnh</p>

<h2>Tóm tắt</h2>
<pre> chuỗi lệnh đầy đủ </pre>
```

### 1.2 Giọng văn

- Tiếng Việt, xưng "bạn", không xưng "chúng ta" sáo rỗng.
- Câu ngắn. Không dùng từ hype: *siêu tốc, thần thánh, vô cùng mạnh mẽ, game-changing*.
- Không emoji trong tiêu đề mục. Không `!!!`.
- Mỗi lệnh phải nói rõ **chạy ở đâu** (máy chủ / máy local / trong container).
- Cảnh báo phá huỷ dữ liệu phải đặt **trước** lệnh, không phải sau.

### 1.3 Những gì bị cấm

- Bài phát hành/phân phối phần mềm, đặc biệt có crack/keygen/patch: **không đăng**. Chuyển `draft`.
- Link tải file nhị phân (.exe, .zip, .msi, .apk) qua file host riêng.
- Nội dung copy nguyên từ nguồn khác không ghi nguồn.
- Emoji làm icon trong nội dung.

---

## 2. Định dạng code block (quan trọng nhất)

### 2.1 Markup chuẩn

Luôn bọc code trong `<pre><code>` có **class ngôn ngữ**. Theme tự sinh header + nút Copy.

```html
<pre><code class="language-bash">sudo systemctl restart nginx</code></pre>
```

Class hợp lệ và cách dùng:

| Class | Dùng cho | Ví dụ nội dung |
|---|---|---|
| `language-bash` | lệnh shell, CLI | `sudo`, `cd`, `curl`, `docker` |
| `language-yaml` | docker-compose, k8s, CI | `version: '3'`, `services:` |
| `language-python` | Python | `import`, `def`, `client =` |
| `language-json` | JSON | `{ "key": "value" }` |
| `language-nginx` | cấu hình nginx | `server { listen 80; }` |
| `language-sql` | SQL | `SELECT`, `CREATE TABLE` |
| `language-text` | output, log, mẫu | kết quả terminal, bảng so sánh |
| `language-html` | HTML | `<div class="...">` |
| `language-powershell` | PowerShell | `Set-ExecutionPolicy` |
| `language-batch` | Windows CMD | `.venv\Scripts\activate.bat` |

### 2.2 Quy tắc nội dung code

1. **Không xuống dòng đầu/cuối** trong `<pre>` — sẽ tạo khoảng trắng thừa.
2. **Không indent** thẻ `<pre>` trong file nguồn — HTML giữ nguyên khoảng trắng đầu dòng.
3. Escape ký tự HTML: `&lt;` `<`, `&gt;` `>`, `&amp;` `&`.
4. Comment trong code phải bằng **tiếng Việt không dấu** hoặc tiếng Anh, không emoji.
5. Mỗi block tối đa ~40 dòng. Dài hơn thì tách theo bước.
6. Lệnh phá huỷ (`rm -rf`, `mkfs`, `parted mklabel`, `DROP`) bắt buộc có comment cảnh báo dòng đầu.

### 2.3 Code nội tuyến

Trong câu văn dùng `<code>` trần cho tên lệnh, file, biến:

```html
<p>Chạy <code>docker compose up -d</code> để khởi động.</p>
```

### 2.4 Cơ chế hoạt động (khi cần sửa)

- CSS: `.dv-code`, `.dv-code__bar`, `.dv-code__lang`, `.dv-code__copy` trong `duyvo26-child/style.css`.
- JS: `duyvo26-child/assets/js/dv-code.js` — tự bọc `<pre>`, đoán ngôn ngữ, thêm nút Copy (`navigator.clipboard` + fallback `execCommand`), tô màu syntax tối giản.
- Chỉ enqueue ở `is_singular('post')` trong `functions.php`.

**Kiểm tra sau khi sửa:**

```bash
ssh duyvo26 'curl -sS -k -H "Host: duyvo26.com" "https://127.0.0.1/?p=<ID>" \
  | grep -c "dv-code"'
```

Hoặc bằng Playwright (xem skill `app-test-verify`).

---

## 3. Tìm ảnh minh hoạ bằng DuckDuckGo

### 3.1 Chuẩn bị môi trường (một lần)

Hệ thống Python có PEP 668 chặn `pip install` toàn cục — **phải dùng venv**:

```bash
python3 -m venv /tmp/imgenv
/tmp/imgenv/bin/pip install --quiet ddgs pillow requests
```

Gói `duckduckgo_search` cũ bị rate-limit, **dùng `ddgs`**.

### 3.2 Truy vấn theo loại bài

Chọn query tiếng Anh, cụ thể, tránh từ chung chung. Ưu tiên **tên công cụ + từ khoá thị giác**.

| Loại bài | Query mẫu |
|---|---|
| Cài đặt công cụ có UI | `nginx proxy manager dashboard`, `<tool> web interface` |
| CLI / terminal | `<tool> terminal command screenshot` |
| Framework / thư viện | `fastapi python logo`, `<lib> code example` |
| Phần cứng | `ssd nvme drive motherboard`, `hard drive closeup` |
| Hệ điều hành | `ubuntu 22.04 desktop screenshot` |
| Khái niệm / kiến trúc | `<concept> architecture diagram` |
| Dịch vụ cloud | `<service> console dashboard` |

**Chiến lược dự phòng:** nếu query đầu không có ảnh đạt chuẩn, thử query rộng hơn hoặc đổi góc nhìn (ví dụ từ `dashboard` sang `logo`).

### 3.3 Bộ lọc ảnh — bắt buộc

Loại ngay theo **domain** (watermark hoặc bản quyền):

```python
BAD_DOMAINS = ("ytimg", "alamy", "adobe", "shutterstock",
               "dreamstime", "gettyimages", "istockphoto")
```

Lọc theo ảnh:

| Tiêu chí | Ngưỡng |
|---|---|
| Chiều rộng | ≥ 900 px |
| Chiều cao | ≥ 450 px |
| Tỉ lệ khung | 1.2 – 2.7 |
| Dung lượng | ≥ 12 KB |
| Độ đa dạng điểm ảnh | ≥ 12 mức xám sau khi resize 32×32 (loại ảnh trắng/đen trơn) |

**Loại thêm bằng mắt:** thumbnail YouTube có chữ lớn, ảnh có watermark mờ, ảnh GIF động, ảnh screenshot có thanh địa chỉ trình duyệt (cắt bỏ hoặc chọn ảnh khác).

### 3.4 Chuẩn hoá về 16:9

Mọi thumbnail đưa về **1600×900** (hoặc giữ tỉ lệ 16:9 nếu ảnh nhỏ hơn):

```python
img = Image.open(src).convert("RGB")
w, h = img.size
if w > 1600:
    img = img.resize((1600, int(h * 1600 / w)), Image.LANCZOS)

w, h = img.size
tr = 16 / 9
if w / h > tr:                       # ảnh quá rộng -> cắt hai bên
    nw = int(h * tr); left = (w - nw) // 2
    img = img.crop((left, 0, left + nw, h))
elif w / h < tr:                     # ảnh quá cao -> cắt lệch lên trên
    nh = int(w / tr); top = max(0, (h - nh) // 3)
    img = img.crop((0, top, w, top + nh))

img.save(dest, "JPEG", quality=86, optimize=True, progressive=True)
```

Cắt lệch **lên trên** (chia 3) vì phần quan trọng của screenshot thường ở nửa trên.

### 3.5 Đặt tên file để SEO

Tên file phải mô tả nội dung, có dấu gạch nối, không dấu tiếng Việt:

```
gmail-smtp-them-email-domain.jpg
fastapi-framework-python.jpg
nginx-proxy-manager-dashboard.jpg
docker-system-prune-disk-space.jpg
```

Gán alt text tiếng Việt mô tả ảnh (**không nhồi từ khoá**).

### 3.6 Upload và gán featured image

Dùng `media_handle_sideload` để WP tự tạo các size và ghi metadata:

```php
require_once ABSPATH . 'wp-admin/includes/image.php';
require_once ABSPATH . 'wp-admin/includes/file.php';
require_once ABSPATH . 'wp-admin/includes/media.php';

$tmp = wp_tempnam( $slug . '.jpg' );
copy( $source_path, $tmp );

$attachment_id = media_handle_sideload(
    array( 'name' => $slug . '.jpg', 'tmp_name' => $tmp ),
    $post_id,
    $alt_text
);

update_post_meta( $attachment_id, '_wp_attachment_image_alt', $alt_text );
set_post_thumbnail( $post_id, $attachment_id );
```

Chạy qua:

```bash
scp import-thumbs.php duyvo26:/tmp/
ssh duyvo26 'cd /www/wwwroot/duyvo26.xyz/wordpress && \
  wp eval-file /tmp/import-thumbs.php --allow-root'
```

### 3.7 Thay ảnh đã gán (giữ nguyên attachment ID)

```php
$att  = 125;
$path = get_attached_file( $att );
copy( '/tmp/new.jpg', $path );
wp_update_attachment_metadata( $att, wp_generate_attachment_metadata( $att, $path ) );
```

Sau đó **phải xoá các file size cũ** nếu tỉ lệ thay đổi, nếu không `-768x432.jpg` vẫn là ảnh cũ.

---

## 4. Quy trình đăng/sửa bài hoàn chỉnh

```
1. Backup DB
2. Viết nội dung ra file local (content/post-<ID>.html)
3. Tìm + chuẩn hoá ảnh (nếu bài chưa có thumbnail)
4. Upload nội dung + ảnh lên server
5. wp eval-file để ghi post_content
6. wp eval-file để gán featured image
7. Xoá cache: wp cache flush + rm -rf wp-content/cache/supercache/*
8. Verify: đếm h2/pre/copy, check HTTP 200, không lỗi console
9. KHÔNG chụp ảnh màn hình. Nếu cần ảnh để đánh giá giao diện, phải hỏi trước — xem skill **screenshot-consent** (quy tắc toàn cục) và dùng **app-test-verify** thay cho `web-gui-tester`
```

### 4.1 Lệnh kiểm tra nhanh

```bash
ssh duyvo26 'cd /www/wwwroot/duyvo26.xyz/wordpress && \
  mysql -uduyvo26_wp -p<PASS> duyvo26_wp -e \
  "SELECT ID, LEFT(post_title,40), LENGTH(post_content) AS chars FROM wp_posts
   WHERE post_type=\"post\" AND post_status=\"publish\"
   ORDER BY LENGTH(post_content) ASC;"'
```

Bài nào `chars < 1500` → viết lại.

### 4.2 Xoá cache (bắt buộc)

```bash
ssh duyvo26 'cd /www/wwwroot/duyvo26.xyz/wordpress && \
  wp cache flush --allow-root; \
  rm -rf wp-content/cache/supercache/*'
```

Không xoá cache thì mọi thay đổi nội dung/theme **không hiện ra**, dễ tưởng là lỗi.

### 4.3 Sự cố thường gặp

| Triệu chứng | Nguyên nhân | Xử lý |
|---|---|---|
| Sửa xong không thấy đổi | WP Super Cache | `rm -rf wp-content/cache/supercache/*` |
| CSS/JS không cập nhật | version trong `style.css` không đổi | tăng `Version:` trong header child theme |
| Ảnh mới vẫn là ảnh cũ | size cũ chưa regenerate | `wp_update_attachment_metadata` hoặc xoá file `-768x*` |
| Nút Copy không hiện | JS không enqueue | kiểm tra `is_singular('post')` và đường dẫn `assets/js/dv-code.js` |
| Bài có `<pre>` lồng nhau | wpautop chèn `<p>` vào code | bọc đúng `<pre><code>`, không xuống dòng thừa |
| Ảnh 16:9 bị méo | dùng `resize` thay vì `crop` | crop theo tỉ lệ như mục 3.4 |

---

## 5. Checklist trước khi báo hoàn thành

- [ ] Đã backup DB
- [ ] Bài ≥ 600 từ, ≥ 5 `<h2>`
- [ ] Mọi code block có `class="language-*"`
- [ ] Không có `<pre>` rỗng, không `<p>` bọc quanh `<pre>`
- [ ] Lệnh phá huỷ có cảnh báo trước
- [ ] Có featured image 16:9, tên file SEO, alt text tiếng Việt
- [ ] Đã xoá cache
- [ ] HTTP 200 trên URL bài viết
- [ ] Không có link tải phần mềm/crack
