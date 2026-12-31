---
name: wifi-marketing
description: Cấu hình WiFi marketing (captive portal quảng cáo) trên router OpenWrt đời thấp (18.06 / ar71xx/tiny, 4MB flash) KHÔNG cần cài gói thêm. Bao gồm: đổi SSID tiếng Việt, sửa WAN, dựng splash đồng bộ website (logo/ảnh/sản phẩm nổi bật), nút kết nối ở cuối trang, sau khi bấm tự mở URL đích, tương thích cả iPhone lẫn Android (điện thoại không auto-redirect), giới hạn phiên 60 phút tự ngắt mạng khi hết hạn, thống kê số thiết bị/lượt kết nối, tự khôi phục sau reboot/firewall restart. Dùng khi người dùng yêu cầu cài/triển khai lại WiFi marketing cho router OpenWrt.
---

# WiFi Marketing trên OpenWrt (không cài gói bổ sung)

## Khi nào dùng skill này
- Router chạy OpenWrt cũ, flash nhỏ (4MB / overlay vài chục KB), **không vừa** `nodogsplash` (~100KB + deps), `coova-chilli` (237KB) hay `opennds` (cần 21.02+).
- Cần luồng: vào WiFi miễn phí → hiện trang quảng cáo (có ảnh + sản phẩm) → bấm **KẾT NỐI WIFI** → cho ra Internet + **tự mở** một URL quảng cáo (ví dụ `https://vuonsamvodung.com/`).

## Nguyên lý (đã chạy thực tế)
```
Client HTTP :80 (bất kỳ domain)
   └─ iptables nat PREROUTING → chain PORTAL
        ├─ MAC đã xác thực / MAC admin → ACCEPT (ra Internet)
        └─ chưa xác thực → REDIRECT :2050
              └─ uhttpd portal (/www/portal) + Lua CGI
                   ├─ /cgi-bin/splash  : HTML splash (đọc MAC từ /proc/net/arp)
                   ├─ /cgi-bin/auth    : thêm rule ACCEPT cho MAC + 302 → URL đích
                   └─ /cgi-bin/redirect: 302 → splash (cho Android generate_204)
```
- Chạy bằng `uhttpd + lua + iptables + dnsmasq` **có sẵn** → chỉ tốn ~45–55 KB overlay.
- Xác thực theo **MAC** (lấy từ `/proc/net/arp` theo `REMOTE_ADDR`), không sợ client đổi IP DHCP.

## Cấu hình mẫu đã triển khai
| Hạng mục | Giá trị |
|---|---|
| Router | TP-Link TL-WR841N v11 · QCA9533 · 32MB RAM · flash 4MB |
| OS | OpenWrt 18.06.2 r7676 (ar71xx/tiny) |
| SSID | `OCOP TRÀ ÔN - WIFI FREE` (mở, không mật khẩu) |
| LAN | `192.168.2.1/24`, DHCP 100–150 |
| WAN | `eth1`, `proto dhcp`, `peerdns 1`, `defaultroute 1` |
| Portal port | `2050` (uhttpd instance `portal`, home `/www/portal`) |
| URL sau kết nối | `https://vuonsamvodung.com/` |
| Thời hạn phiên | `3600` giây (60 phút) — hết hạn tự cắt Internet của MAC đó, bắt xem lại splash |
| Admin MAC whitelist | `00:e0:0d:02:58:fe` (luôn vào được LuCI/SSH) |
| Thương hiệu | Trà Hoa Sâm Võ Dũng · OCOP Trà Ôn · `#C81E1E` · Be Vietnam Pro/Lora · hotline `0907 73 73 09` |

## Quy trình triển khai

### 0. Kết nối SSH từ Windows (không có sshpass)
```powershell
$dest='C:\Temp\Posh-SSH'; New-Item -ItemType Directory -Force $dest | Out-Null
Invoke-WebRequest 'https://www.powershellgallery.com/api/v2/package/Posh-SSH' -OutFile "$dest\p.zip"
Expand-Archive "$dest\p.zip" "$dest\module" -Force
Import-Module "$dest\module\Posh-SSH.psd1" -Force
$cred = New-Object System.Management.Automation.PSCredential('root', (ConvertTo-SecureString 'root' -AsPlainText -Force))
$s = New-SSHSession -ComputerName '192.168.2.1' -Credential $cred -AcceptKey
Invoke-SSHCommand -SessionId $s.SessionId -Command 'uname -a; df -h /overlay; ifconfig eth1 | head -4'
```
> `Set-SCPItem` dùng để upload file (giữ nguyên UTF-8); output SSH có thể bị console bỏ dấu tiếng Việt nhưng **byte trên router vẫn đúng** — kiểm tra bằng `wc -c`.

### 1. Chẩn đoán trước khi làm
```sh
cat /etc/config/network; ip addr; ip route; cat /etc/resolv.conf
cat /tmp/dhcp.leases; cat /proc/net/arp; df -h /overlay; logread | tail -30
```
- `eth1: NO-CARRIER` → dây chưa cắm đúng **cổng WAN (xanh / Internet)**; chưa có default route & DNS thì điện thoại **không dò được captive portal**.
- Overlay < 100KB → **không** cài `nodogsplash` / `coova-chilli`, dùng portal nhẹ này.

### 2. Đổi SSID tiếng Việt (an toàn mọi encoding)
BusyBox trên router không có `base64`, dùng octal UTF-8:
```powershell
$oct = ([Text.Encoding]::UTF8.GetBytes('OCOP TRÀ ÔN - WIFI FREE') | % { '\{0}' -f ([Convert]::ToString($_,8)) }) -join ''
# trên router:
# uci set wireless.default_radio0.ssid="$(printf '\117\103\...')"; uci commit wireless; wifi up
```
Kiểm tra: `grep ssid /etc/config/wireless | wc -c` (phải bằng số byte UTF-8 + phần cố định), `wifi status`.

### 3. Sửa WAN
```sh
uci set network.wan.proto='dhcp'
uci set network.wan.peerdns='1'
uci set network.wan.defaultroute='1'
uci commit network; ifup wan
```
Nếu modem cần **PPPoE**: đổi `proto='pppoe'`, thêm `username`, `password`. Nếu modem phát cùng dải `192.168.2.x` → đổi LAN router sang `192.168.10.1` để tránh trùng.

### 4. Cài portal (copy `files/` lên router)
```powershell
# uhttpd instance
uci set uhttpd.portal='uhttpd'
uci set uhttpd.portal.listen_http='0.0.0.0:2050'
uci set uhttpd.portal.home='/www/portal'
uci set uhttpd.portal.cgi_prefix='/cgi-bin'
uci set uhttpd.portal.index_file='index.html'
uci set uhttpd.portal.rfc1918_filter='0'
uci set uhttpd.portal.redirect_https='0'
uci set uhttpd.portal.max_requests='5'
uci set uhttpd.portal.max_connections='50'
uci set uhttpd.portal.script_timeout='20'
uci set uhttpd.portal.network_timeout='15'
uci set uhttpd.portal.http_keepalive='0'
uci set uhttpd.portal.error_page='/cgi-bin/splash'
uci add_list uhttpd.portal.alias='/generate_204=/cgi-bin/redirect'
uci add_list uhttpd.portal.alias='/gen_204=/cgi-bin/redirect'
uci commit uhttpd
```
Upload:
- `files/wifiportal.init` → `/etc/init.d/wifiportal` (`chmod 755`), symlink `/etc/rc.d/S99wifiportal`
- `files/99-wifiportal.hotplug` → `/etc/hotplug.d/iface/99-wifiportal` (`chmod 755`)
- `files/firewall.user` → `/etc/firewall.user`
- `files/splash.lua` → `/www/portal/cgi-bin/splash` (`chmod 755`)
- `files/auth.lua` → `/www/portal/cgi-bin/auth` (`chmod 755`)
- `files/redirect.cgi` → `/www/portal/cgi-bin/redirect` (`chmod 755`)
- `files/index.html` → `/www/portal/index.html`
- `files/img/*` → `/www/portal/img/` (logo ~3.6KB + ảnh sản phẩm nén ~5KB/ảnh, tổng ~19KB)

Chạy: `/etc/init.d/wifiportal start`

### 4b. Giới hạn phiên 60 phút (tự ngắt mạng)
- `auth.lua` ghi `MAC <epoch>` vào `/tmp/portal_auth.txt` mỗi lần bấm nút (bấm lại = reset 60 phút).
- Hàm `expire` trong `/etc/init.d/wifiportal` kiểm tra mỗi phút qua cron: quá `SESSION_SECONDS=3600` → xoá `ACCEPT` khỏi nat `PORTAL`, thêm `DROP` ở `filter FORWARD` cho MAC đó (ghi vào `/tmp/portal_block.txt`), nên máy đó mất Internet hoàn toàn; HTTP vẫn bị chuyển về splash để bấm xác thực lại.
- Cài cron trên router (BusyBox crond):
```sh
mkdir -p /etc/crontabs
echo "* * * * * /etc/init.d/wifiportal expire >/dev/null 2>&1" > /etc/crontabs/root
/etc/init.d/cron enable; /etc/init.d/cron restart
```
- Đổi thời hạn: sửa `SESSION_SECONDS` trong `/etc/init.d/wifiportal` (vd. `1800` = 30 phút).
- Khi MAC bấm xác thực lại, `auth.lua` tự xoá `DROP` + xoá khỏi `portal_block.txt` và reset mốc thời gian.

### 4c. Thống kê số người đã kết nối
- `auth.lua` ghi bền vào flash (JFFS2) mỗi lần xác thực:
  - `/etc/wifiportal_seen.txt` — danh sách MAC duy nhất đã từng kết nối (để đếm thiết bị khác nhau).
  - `/etc/wifiportal_stats.txt` — `total=<tổng lượt>`, `day=<YYYY-MM-DD>`, `daycount=<lượt hôm nay>`.
- Trang thống kê (chỉ xem trong LAN `192.168.2.x`): `http://192.168.2.1:2050/cgi-bin/stats`
  - Hiển thị: thiết bị khác nhau đã kết nối (tất cả), lượt kết nối hôm nay, tổng lượt, số đang hoạt động + MAC + thời gian còn lại, số phiên đã hết hạn chờ xác thực lại; tự làm mới 30 giây.
- Lưu ý flash: file ghi trực tiếp lên overlay mỗi lần khách bấm kết nối; theo dõi dung lượng trống (`df -h /overlay`) vì flash chỉ 4MB.

### 5. Đồng bộ giao diện với website đích
1. Tải HTML trang đích (nếu DNS trả IPv6 treo, ép IPv4: `curl --resolve domain:443:<IPv4>`).
2. Lấy: `title`, màu primary (`css/app.css`), font, URL logo, danh sách sản phẩm nổi bật (tên / giá / ảnh).
3. **Nén ảnh prod down ~160×160 JPEG q≈55** (~5KB/ảnh) lưu local `/www/portal/img/p1.jpg…` để hiện tức thì kể cả khi WAN chưa có mạng (logo ~150×150 WebP ~3.6KB); giữ tổng ảnh ≤20KB vì overlay 4MB rất chật.
3. **Đọc firmware / chỉnh file `.bin`** → load `skill: openwrt-firmware-edit` (tách kernel+rootfs, sửa uci-defaults/wireless/shadow, repack squashfs, cập nhật header, flash `mtd`).
4. Sửa bảng `products` trong `splash.lua`; sửa `TARGET` trong `auth.lua` thành URL đích.
5. Nút **KẾT NỐI WIFI** đặt **cuối trang** (sau sản phẩm); chỉ dùng **thanh nổi cố định** “⬇ Kéo xuống để kết nối WiFi” (chạm vào để tự cuộn tới nút, tự ẩn khi nút vào tầm nhìn) cho người ít rành công nghệ — không lặp lại hướng dẫn 2 bước ở hero.

### 6. Tương thích iOS vs Android (quan trọng)
- **iOS**: dò `captive.apple.com/hotspot-detect.html`, kỳ vọng chữ `Success`; nhận splash 200 HTML → **tự bật CNA**.
- **Điện thoại không auto-redirect**: `auth.lua` nhận diện UA (iPhone/iPad/iPod/Android/Mobile…) → trả trang 200 "Kết nối WiFi thành công" kèm nút bấm tay sang `vuonsamvodung.com`, không dùng 302 (vì CNA tự đóng khi có mạng, làm mất trang đích). Máy tính vẫn nhận `302 → vuonsamvodung.com`. `splash.lua` cũng đổi dòng hint theo UA.
- **Android**: dò `connectivitycheck.gstatic.com/generate_204`, kỳ vọng **204** hoặc **302 redirect**. Vì vậy `redirect.cgi` + alias trả **302 → `/cgi-bin/splash`** là bắt buộc để Android tự mở trình duyệt portal (nếu chỉ trả 200 HTML thì đa số Android chỉ hiện thông báo "Đăng nhập vào mạng Wi-Fi").
- Khi **WAN chưa có mạng**: `dns_mode()` trỏ các domain dò (Google/Apple/MS/Firefox) về `192.168.2.1` để thiết bị vẫn thấy cổng đăng nhập; khi WAN lên (`hotplug iface`) tự bỏ override.
- Android có **4G/SIM** đang bật hoặc **Private DNS (DoH)** → dò qua mạng di động / cache cũ → không hiện portal: hướng dẫn tắt 4G, đặt Private DNS = Tự động, tắt/bật lại WiFi.

### 7. Kiểm thử end-to-end
```powershell
# Giả lập client chưa xác thực (tạm bỏ rule admin MAC)
# Truy cập http://connectivitycheck.gstatic.com/generate_204 → phải nhận 302 hoặc splash HTML
# Gọi /cgi-bin/auth → phải nhận 302 Location: <URL đích> và MAC xuất hiện trong iptables PORTAL
```
Trên router:
```sh
iptables -t nat -L PORTAL -v -n
cat /tmp/portal_auth.txt
/etc/init.d/firewall restart   # chain PORTAL phải tự dựng lại, không lỗi
/etc/init.d/wifiportal restart # kiểm tra Sau restart vẫn chạy
```

## Bảng file trong skill
| File | Đích trên router | Vai trò |
|---|---|---|
| `wifiportal.init` | `/etc/init.d/wifiportal` | setup_rules, dns_mode, expire (cắt phiên >60 phút), start/stop, EXTRA_COMMANDS |
| `99-wifiportal.hotplug` | `/etc/hotplug.d/iface/99-wifiportal` | cập nhật DNS khi wan up/down |
| `firewall.user` | `/etc/firewall.user` | dựng lại chain PORTAL sau firewall restart |
| `splash.lua` | `/www/portal/cgi-bin/splash` | trang splash (logo, hero, 3 sản phẩm, nút cuối) |
| `auth.lua` | `/www/portal/cgi-bin/auth` | whitelist MAC + ghi mốc thời gian + xoá block hết hạn + ghi thống kê + 302 sang URL đích (máy tính) / trang 200 thành công (điện thoại) |
| `stats.lua` | `/www/portal/cgi-bin/stats` | Trang thống kê số thiết bị/lượt kết nối (chỉ LAN), tự làm mới 30s |
| `redirect.cgi` | `/www/portal/cgi-bin/redirect` | 302 cho `generate_204` (Android) |
| `index.html` | `/www/portal/index.html` | meta refresh → `/cgi-bin/splash` |
| `img/logo.webp`, `img/p1..p3.jpg` | `/www/portal/img/` | logo + ảnh sản phẩm nén local |

## Lưu ý / giới hạn
- Flash 4MB → tổng addition ~50–60KB; luôn giữ ≥30KB trống cho JFFS2 GC.
- OpenWrt 18.06 / ar71xx đã EOL; nếu cần `opennds`/nhiều tính năng hơn (voucher, thời hạn, băng thông) → dùng router flash ≥8–16MB chạy OpenWrt 21.02+/23.05.
- Portal xác thực theo MAC → danh sách `/tmp/portal_auth.txt` mất khi reboot (user bấm lại nút 1 lần); cấu hình không mất.
- Giới hạn 60 phút tính từ lúc bấm nút; cron chạy mỗi phút nên có thể trễ tối đa ~60 giây. Hết hạn: thêm `DROP` ở FORWARD cho MAC (cắt Internet), vẫn redirect HTTP về splash để xác thực lại; `/tmp/portal_block.txt` mất khi reboot/firewall flush nhưng `setup_rules` tự dựng lại theo file.
- Không nên dùng popup `window.open` sau kết nối (trình duyệt chặn) → luôn dùng **HTTP 302 chuyển trang**.
