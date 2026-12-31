---
name: openwrt-firmware-edit
description: "Chỉnh sửa trực tiếp file .bin firmware OpenWrt (factory TP-Link v1 / squashfs) trước khi flash: tách kernel + rootfs, sửa /etc/uci-defaults, /etc/config/wireless, /etc/shadow để mặc định LAN 192.168.2.1, bật WiFi sẵn, đặt mật khẩu SSH, tắt IPv6; repack squashfs, cập nhật rootfs_length trong TP-Link header, kiểm tra và flash qua SSH mtd. Actions: edit bin, patch firmware, repack squashfs, set default IP, preview wifi, flash mtd. Dùng khi người dùng yêu cầu sửa/chỉnh file .bin OpenWrt hoặc cài OpenWrt với cấu hình mặc định sẵn."
---

# OpenWrt Firmware Editor (chỉnh file `.bin` trước khi flash)

## Khi nào dùng skill này
- Cần tạo firmware OpenWrt **có cấu hình mặc định sẵn** (LAN IP `192.168.2.1`, WiFi bật sẵn, SSID tiếng Việt, mật khẩu root, tắt IPv6) trước khi flash.
- Cần đổi cấu hình mà không muốn sau khi flash phải cắm LAN cáp/SSH cấu hình tay.
- File đầu vào thường có dạng `openwrt-18.06.9-ar71xx-tiny-tl-wr841-v9-squashfs-factory.bin` (TP-Link v1 header + kernel + squashfs rootfs, tổng `0x3c0000` = 3,932,160 bytes).

> Skill **cấu hình portal WiFi marketing sau khi OpenWrt chạy** nằm ở `skill: wifi-marketing`. Skill này **chỉ chỉnh file .bin** và flash.

## Yêu cầu công cụ
```bash
brew install squashfs      # cung cấp unsquashfs / mksquashfs (có xz)
which xz python3 openssl
```
Router mục tiêu cần SSH (DD-WRT hoặc OpenWrt) + lệnh `mtd`; với DD-WRT dùng `mtd -f -r write ... linux`.

## File mẫu đã chỉnh sẵn trong skill
- `files/openwrt-18.06.9-ar71xx-tiny-tl-wr841-v9-squashfs-factory-ocop.bin`
  - Target: **TP-Link TL-WR841N/ND v9** (QCA9533, 32MB RAM, 4MB flash)
  - OpenWrt **18.06.9 r8077-7cbbab7246** (`ar71xx/tiny`)
  - Size: `3,932,160` bytes; **MD5 `afd075768318ec97636d241f9303b623`**
  - Mặc định đã chỉnh: LAN **`192.168.2.1/24`**, DHCP `.100–.249` lease 12h, WiFi bật sẵn **`OCOP TRÀ ÔN - WIFI FREE`** (mở, kênh 11 HT20), SSH `root / 26122001`, tắt IPv6 WAN6/DHCPv6/RA.
- `scripts/extract_factory.py` — tách `rootfs.squashfs` + `kernel.bin` từ factory TP-Link v1.
- `scripts/pack_factory.py` — thay rootfs mới vào `.bin`, cập nhật `rootfs_length` big-endian tại header offset `0x8c`, pad 0 đến hết 3,932,160 bytes.
- `examples/wireless`, `examples/99-ocop` — file cấu hình mẫu để copy vào rootfs.

## Quy trình từng bước

### 1. Tách firmware
```bash
python3 scripts/extract_factory.py <orig-factory-v9.bin> work/
unsquashfs -d work/rootfs work/rootfs.squashfs
```
Header TP-Link v1 dạng big-endian tại `0x80`: `kernel_offset`, `kernel_length`, `rootfs_offset`, `rootfs_length` (offset `0x88`/`0x8c`). Không sửa kernel/header hw-id.

### 2. Sửa cấu hình mặc định trong rootfs
**WiFi bật sẵn** `work/rootfs/etc/config/wireless`:
```uci
config wifi-device 'radio0'
	option type 'mac80211'
	option hwmode '11g'
	option path 'platform/qca953x_wmac'
	option macaddr 'C0:4A:00:D0:1E:76'
	option htmode 'HT20'
	option channel '11'
	option country 'VN'
	option disabled '0'

config wifi-iface 'default_radio0'
	option device 'radio0'
	option network 'lan'
	option mode 'ap'
	option ssid 'OCOP TRÀ ÔN - WIFI FREE'
	option encryption 'none'
```
> `macaddr` lấy đúng MAC WiFi của thiết bị (DD-WRT/OpenWrt status); dùng `path` + `macaddr` để OpenWrt tự tìm PHY đúng. SSID UTF-8 lưu trực tiếp trong file.

**LAN IP + DHCP + tắt IPv6** tạo `work/rootfs/etc/uci-defaults/99-ocop` (chmod 755):
```sh
#!/bin/sh
uci -q set network.lan.ipaddr='192.168.2.1'
uci -q set network.lan.netmask='255.255.255.0'
uci -q delete network.lan.ip6assign
uci -q set dhcp.lan.start='100'
uci -q set dhcp.lan.limit='150'
uci -q set dhcp.lan.leasetime='12h'
uci -q set dhcp.lan.dhcpv6='disabled'
uci -q set dhcp.lan.ra='disabled'
uci -q delete dhcp.lan.ra_management
uci -q delete network.wan6
uci -q delete network.globals
uci -q commit network
uci -q commit dhcp
exit 0
```
Script trong `/etc/uci-defaults` chạy **sau** `/bin/config_generate` và tự xóa sau lần boot đầu.

**Mật khẩu root (SSH)** sửa `work/rootfs/etc/shadow` dòng `root::...`:
```bash
HASH=$(openssl passwd -1 -salt ocop26122001 '26122001')
# sửa dòng root thành: root:<HASH>:0:0:99999:7:::
chmod 600 work/rootfs/etc/shadow
```
Giữ `work/rootfs/etc/config/dropbear` mặc định (`PasswordAuth on`, `RootPasswordAuth on`, port 22).

### 3. Repack squashfs + đóng gói .bin
```bash
cd work
mksquashfs rootfs new.sqfs -noappend -comp xz -b 262144 -all-root -no-xattrs -nopad -quiet
unsquashfs -s new.sqfs | head -15     # phải là squashfs 4:0 xz block 262144
cd ..
python3 scripts/pack_factory.py orig.bin work/new.sqfs new.bin
```
- `pack_factory.py` kiểm tra `len(new.sqfs) <= len(orig) - rootfs_offset` (với WR841 v9 còn dư ~280KB), cập nhật `rootfs_length`, pad `0x00` đến hết file (giữ nguyên kích thước `3,932,160`).
- Kiểm tra lại: `wc -c new.bin`, `md5 new.bin`, `unsquashfs -s`; nhớ `chmod 755`/`600` đúng cho script/shadow.

### 4. Flash qua SSH bằng `mtd`
```bash
P=new.bin
md5sum "$P"
cat "$P" | sshpass -p '<pass>' ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
  -o HostKeyAlgorithms=ssh-rsa -o KexAlgorithms=diffie-hellman-group14-sha1,diffie-hellman-group1-sha1 \
  root@<router-ip> 'cat > /tmp/fw.bin; sync; wc -c </tmp/fw.bin; md5sum /tmp/fw.bin'
# Kiểm tra md5 trên router khớp rồi mới ghi:
sshpass -p '<pass>' ssh ... root@<router-ip> 'sync; /sbin/mtd -f -r write /tmp/fw.bin linux'
```
- Trên DD-WRT: partition `linux` (mtd1) = `0x3c0000` = 3,932,160 bytes; `-f` bắt buộc vì file factory TP-Link có header riêng, không phải TRX.
- SSH sẽ đứt khi reboot; đợi 60–120 giây rồi SSH lại **`root@<ip>` với mật khẩu đã đặt trong shadow**.
- Lưu ý: router sẽ **đổi sang LAN IP trong uci-defaults** và WiFi bật theo config; nếu sai file/model có thể brick — cần TFTP/LAN recovery dự phòng.

### 5. Sau khi OpenWrt lên
- Kiểm tra: `uname -a`, `/etc/openwrt_release`, `uci get network.lan.ipaddr`, `iw dev` (SSID/channel), `ifstatus wan`.
- Cài portal WiFi marketing tiếp bằng `skill: wifi-marketing` (copy files → `/www/portal`, `/etc/init.d/wifiportal`, cron 60 phút, `uci uhttpd.portal`, tắt LuCI nếu dùng SSH).

## Lưu ý an toàn
- Luôn kiểm tra **tem model/version** và **header file** khớp nhau (ví dụ `file` hiện `firmware 841 v9 OpenWrt r8077...`).
- Không sửa kernel hay field hw-id trong header TP-Link.
- Nếu repack làm squashfs phình quá giới hạn, bỏ bớt file hoặc nén lại; không cắt bớt rootfs.
- Sau khi có bản gốc hợp lệ, giữ lại file gốc và MD5 để đối chiếu.
