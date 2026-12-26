---
name: screenshot-consent
description: >
  Quy tắc TOÀN CỤC về ảnh màn hình: ĐƯỢC PHÉP chụp để kiểm tra/verify giao diện khi cần, không cần
  xin phép từng lần. Ưu tiên window-only / headless / simctl / adb — không raise cửa sổ, không chiếm
  màn hình người dùng đang làm việc. Đọc ảnh bằng MCP `ocr` (Apple Vision) hoặc subagent `vision`.
  Không chụp cửa sổ không liên quan, không chụp mật khẩu/token/dữ liệu riêng tư.
  Từ khóa: chụp ảnh màn hình, screenshot, verify UI, window-only, headless, simctl, adb, ocr, vision.
argument-hint: "[capture]"
metadata:
  author: duyvo26
  version: "2.0.0"
---

# Skill: Ảnh màn hình khi kiểm tra giao diện — Quy tắc Toàn cục

> **QUY TẮC: ĐƯỢC PHÉP chụp ảnh màn hình**, không cần xin phép từng lần.
> Chụp ở chế độ ít xâm phạm và không chiếm màn hình người dùng đang làm việc.

## 1. Khi nào chụp
- Verify UI sau thay đổi: layout, responsive, trạng thái lỗi, màu sắc, icon.
- Khi cần "nhìn" kết quả render mà DOM metrics không trả lời được.

## 2. Cách chụp (ít xâm phạm)
| Nền tảng | Cách chụp |
|---|---|
| Web | Playwright headless `page.screenshot()`, hoặc Chrome/Chromium `--headless --screenshot` |
| macOS app | window-only: `screencapture -l<windowID> -o -x out.png` (không raise, không tiếng) |
| iOS simulator | `xcrun simctl io booted screenshot out.png` |
| Android | `adb exec-out screencap -p > out.png` |

Tránh `screencapture` toàn màn hình / `-i` / `-w` khi người dùng đang làm việc.

## 3. Đọc ảnh (OCR local, phân tích hình ảnh qua provider vision)
- Text trong ảnh (OCR): MCP `ocr` → `mcp__ocr__ocr_extract_text` (Apple Vision, offline, không upload).
- Phân tích nội dung/hình ảnh (bố cục, màu sắc, icon, biểu đồ): được phép gửi ảnh lên model vision của provider đang cấu hình.
- Lưu ảnh tạm dưới `<project>/_tmp/vision/`, xoá khi không còn cần.

## 4. An toàn
- Không chụp cửa sổ không liên quan, không chụp hoặc gửi mật khẩu/token/email riêng tư.
- OCR luôn chạy local; chỉ gửi ảnh lên provider vision đang cấu hình khi thực sự cần phân tích hình ảnh.
