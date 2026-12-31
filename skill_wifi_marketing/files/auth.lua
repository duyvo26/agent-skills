#!/usr/bin/lua

local TARGET = "https://vuonsamvodung.com/"
local ADMIN_MAC = "00:e0:0d:02:58:fe"
local IPT = "/usr/sbin/iptables"
local ip = os.getenv("REMOTE_ADDR") or ""
local qs = os.getenv("QUERY_STRING") or ""
local ua = os.getenv("HTTP_USER_AGENT") or ""
local is_mobile = ua:match("iPhone") or ua:match("iPad") or ua:match("iPod")
	or ua:match("Android") or ua:match("Mobile") or ua:match("Windows Phone")
	or ua:match("Opera Mini") or ua:match("IEMobile")

local mac = qs:match("mac=([%xX:]+)")
if mac then mac = mac:lower() end

local f = io.open("/proc/net/arp", "r")
if f then
	for line in f:lines() do
		local a, b, c, d, e, iface = line:match("^(%S+)%s+(%S+)%s+(%S+)%s+(%S+)%s+(%S+)%s+(%S+)")
		if a == ip and c ~= "0x0" then
			mac = d:lower()
			break
		end
	end
	f:close()
end

if not mac or not mac:match("^%x%x:%x%x:%x%x:%x%x:%x%x:%x%x$") then
	io.write("Status: 400 Bad Request\r\nContent-Type: text/plain; charset=utf-8\r\n\r\nMAC khong hop le")
	return
end

local check = IPT .. " -t nat -C PORTAL -m mac --mac-source " .. mac .. " -j ACCEPT >/dev/null 2>&1"
if os.execute(check) ~= 0 then
	os.execute(IPT .. " -t nat -I PORTAL 1 -m mac --mac-source " .. mac .. " -j ACCEPT >/dev/null 2>&1")
end

-- Clear expired-session block (if any)
if mac ~= ADMIN_MAC then
	while os.execute(IPT .. " -D FORWARD -m mac --mac-source " .. mac .. " -j DROP >/dev/null 2>&1") == 0 do end
	local bf = io.open("/tmp/portal_block.txt", "r")
	if bf then
		local keep = {}
		for line in bf:lines() do
			local bm = line:match("^(%S+)")
			if bm and bm:lower() ~= mac then table.insert(keep, bm) end
		end
		bf:close()
		local bw = io.open("/tmp/portal_block.txt", "w")
		if bw then
			for _, bm in ipairs(keep) do bw:write(bm .. "\n") end
			bw:close()
		end
	end
end

-- Record / refresh authentication time (epoch seconds)
local af = io.open("/tmp/portal_auth.txt", "r")
local lines = {}
if af then
	for line in af:lines() do
		local m = line:match("^(%S+)")
		if m and m:lower() ~= mac then table.insert(lines, line) end
	end
	af:close()
end
if mac ~= ADMIN_MAC then table.insert(lines, mac .. " " .. os.time()) end
local aw = io.open("/tmp/portal_auth.txt", "w")
if aw then
	for _, l in ipairs(lines) do aw:write(l .. "\n") end
	aw:close()
end

-- Persistent connection statistics (unique MACs + total/day auth counters)
local function count_connect(m)
	local seen_path = "/etc/wifiportal_seen.txt"
	local seen = {}
	local sf = io.open(seen_path, "r")
	if sf then
		for line in sf:lines() do
			local mm = line:match("^%s*(%x%x:%x%x:%x%x:%x%x:%x%x:%x%x)")
			if mm then seen[mm:lower()] = true end
		end
		sf:close()
	end
	if not seen[m] then
		local sfw = io.open(seen_path, "a")
		if sfw then sfw:write(m .. "\n"); sfw:close() end
	end

	local stats_path = "/etc/wifiportal_stats.txt"
	local total, day, daycount = 0, "", 0
	local rf = io.open(stats_path, "r")
	if rf then
		local content = rf:read("*a"); rf:close()
		total = tonumber(content:match("total=(%d+)")) or 0
		day = content:match("day=([^\n]+)") or ""
		daycount = tonumber(content:match("daycount=(%d+)")) or 0
	end
	local today = os.date("%Y-%m-%d")
	if day ~= today then day = today; daycount = 0 end
	total = total + 1
	daycount = daycount + 1
	local wf = io.open(stats_path, "w")
	if wf then
		wf:write("total=" .. total .. "\nday=" .. day .. "\ndaycount=" .. daycount .. "\n")
		wf:close()
	end
end
if mac ~= ADMIN_MAC then count_connect(mac) end

-- Phones: do NOT auto-redirect to target site (captive portal closes too fast)
if is_mobile then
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
<title>Đã kết nối WiFi - OCOP TRÀ ÔN - WIFI FREE</title>
<style>
body{font-family:-apple-system,BlinkMacSystemFont,Arial,sans-serif;background:#fffbf2;color:#1f2937;text-align:center;padding:48px 20px;margin:0}
.ok{width:72px;height:72px;line-height:72px;border-radius:50%;background:#c81e1e;color:#fff;font-size:40px;margin:0 auto 18px}
h1{font-size:22px;color:#3f2410;margin:0 0 10px}
p{font-size:14px;color:#6b7280;line-height:1.5;margin:0 0 22px}
.btn{display:inline-block;background:#c81e1e;color:#fff;text-decoration:none;font-weight:700;padding:12px 22px;border-radius:10px}
small{display:block;margin-top:14px;color:#9ca3af;font-size:12px}
</style>
</head>
<body>
<div class="ok">&#10003;</div>
<h1>Kết nối WiFi thành công</h1>
<p>Bạn có thể đóng cửa sổ này và sử dụng Internet.</p>
<a class="btn" href="]] .. TARGET .. [[">Truy cập vuonsamvodung.com</a>
<small>OCOP TRÀ ÔN - WIFI FREE &middot; Trà Hoa Sâm Võ Dũng</small>
</body>
</html>
]])
	return
end

io.write("Status: 302 Found\r\n")
io.write("Location: " .. TARGET .. "\r\n")
io.write("Cache-Control: no-store, no-cache, must-revalidate\r\n")
io.write("Connection: close\r\n\r\n")
