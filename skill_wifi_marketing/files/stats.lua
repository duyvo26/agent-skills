#!/usr/bin/lua
-- WiFi marketing connection statistics (LAN only)

local ip = os.getenv("REMOTE_ADDR") or ""
if not ip:match("^192%.168%.2%.") then
	io.write("Status: 403 Forbidden\r\nContent-Type: text/plain; charset=utf-8\r\n\r\nChi xem duoc trong mang LAN (192.168.2.x)")
	return
end

local total, day, daycount = 0, "-", 0
local rf = io.open("/etc/wifiportal_stats.txt", "r")
if rf then
	local content = rf:read("*a"); rf:close()
	total = tonumber(content:match("total=(%d+)")) or 0
	day = content:match("day=([^\n]+)") or "-"
	daycount = tonumber(content:match("daycount=(%d+)")) or 0
end

local unique = 0
local sf = io.open("/etc/wifiportal_seen.txt", "r")
if sf then
	for line in sf:lines() do
		if line:match("^%x%x:%x%x:%x%x:%x%x:%x%x:%x%x") then unique = unique + 1 end
	end
	sf:close()
end

local now = os.time()
local active = {}
local af = io.open("/tmp/portal_auth.txt", "r")
if af then
	for line in af:lines() do
		local m, ts = line:match("^(%S+)%s+(%d+)")
		if m and ts then
			local left = 3600 - (now - tonumber(ts))
			if left > 0 then
				table.insert(active, { mac = m, left = math.ceil(left / 60) })
			end
		end
	end
	af:close()
end

local blocked = 0
local bf = io.open("/tmp/portal_block.txt", "r")
if bf then
	for line in bf:lines() do
		if line:match("^%x%x:%x%x:%x%x:%x%x:%x%x:%x%x") then blocked = blocked + 1 end
	end
	bf:close()
end

local rows = ""
for _, a in ipairs(active) do
	rows = rows .. "<tr><td>" .. a.mac .. "</td><td>" .. a.left .. " phút</td></tr>"
end
if rows == "" then rows = "<tr><td colspan='2'>Chưa có thiết bị nào đang hoạt động</td></tr>" end

io.write("Content-Type: text/html; charset=utf-8\r\n")
io.write("Cache-Control: no-store, no-cache, must-revalidate\r\n")
io.write("Pragma: no-cache\r\n")
io.write("Connection: close\r\n\r\n")
io.write([[
<!DOCTYPE html>
<html lang="vi">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta http-equiv="refresh" content="30">
<title>Thống kê kết nối WiFi - OCOP TRÀ ÔN - WIFI FREE</title>
<style>
*{box-sizing:border-box}
body{font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Arial,sans-serif;background:#fffbf2;color:#1f2937;margin:0;padding:20px 14px}
.wrap{max-width:760px;margin:0 auto}
h1{font-size:20px;color:#3f2410;margin:0 0 4px}
.sub{font-size:12px;color:#6b7280;margin-bottom:16px}
.cards{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:12px;margin-bottom:18px}
@media(min-width:640px){.cards{grid-template-columns:repeat(4,minmax(0,1fr))}}
.card{background:#fff;border:1px solid #ece3d3;border-radius:14px;padding:14px;box-shadow:0 2px 10px rgba(63,36,16,.05)}
.card .n{font-size:28px;font-weight:800;color:#c81e1e;line-height:1.1}
.card .l{font-size:12px;color:#6b7280;margin-top:5px}
.box{background:#fff;border:1px solid #ece3d3;border-radius:14px;padding:14px;margin-bottom:14px}
.box h2{font-size:15px;color:#3f2410;margin:0 0 10px}
table{width:100%;border-collapse:collapse;font-size:13px}
th,td{text-align:left;padding:8px 6px;border-bottom:1px solid #f1e8da}
th{color:#6b7280;font-weight:600;font-size:11px;text-transform:uppercase;letter-spacing:.5px}
tr:last-child td{border-bottom:0}
a{color:#c81e1e;font-weight:700;text-decoration:none;font-size:13px}
.note{font-size:11px;color:#9ca3af;margin-top:12px;line-height:1.5}
</style>
</head>
<body>
<div class="wrap">
<h1>Thống kê WiFi OCOP TRÀ ÔN - WIFI FREE</h1>
<div class="sub">Cập nhật: ]] .. os.date("%H:%M:%S - %d/%m/%Y") .. [[ &middot; Tự làm mới sau 30 giây</div>
<div class="cards">
	<div class="card"><div class="n">]] .. unique .. [[</div><div class="l">Thiết bị khác nhau đã kết nối (tất cả)</div></div>
	<div class="card"><div class="n">]] .. daycount .. [[</div><div class="l">Lượt kết nối hôm nay (]] .. day .. [[)</div></div>
	<div class="card"><div class="n">]] .. total .. [[</div><div class="l">Tổng lượt kết nối đã ghi</div></div>
	<div class="card"><div class="n">]] .. #active .. [[</div><div class="l">Đang hoạt động (còn hạn 60 phút)</div></div>
</div>
<div class="box">
	<h2>Thiết bị đang hoạt động (]] .. #active .. [[)</h2>
	<table><tr><th>MAC</th><th>Còn lại</th></tr>]] .. rows .. [[</table>
</div>
<div class="box">
	<h2>Phiên đã hết hạn chờ xác thực lại: ]] .. blocked .. [[</h2>
	<div class="note">Mỗi thiết bị được dùng tối đa 60 phút kể từ lúc bấm KẾT NỐI WIFI; hết hạn sẽ bị ngắt mạng và cần bấm xác thực lại trên trang chủ WiFi.</div>
</div>
<a href="/cgi-bin/splash">&larr; Về trang kết nối WiFi</a>
</div>
</body>
</html>
]])
