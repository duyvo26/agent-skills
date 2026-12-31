#!/usr/bin/lua

local TARGET = "https://vuonsamvodung.com/"
local ip = os.getenv("REMOTE_ADDR") or ""
local qs = os.getenv("QUERY_STRING") or ""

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

local check = "/usr/sbin/iptables -t nat -C PORTAL -m mac --mac-source " .. mac .. " -j ACCEPT >/dev/null 2>&1"
if os.execute(check) ~= 0 then
	os.execute("/usr/sbin/iptables -t nat -I PORTAL 1 -m mac --mac-source " .. mac .. " -j ACCEPT >/dev/null 2>&1")
end

local log = io.open("/tmp/portal_auth.txt", "a+")
if log then
	local exists = false
	for line in log:lines() do
		if line:lower() == mac then exists = true end
	end
	if not exists then log:write(mac .. "\n") end
	log:close()
end

io.write("Status: 302 Found\r\n")
io.write("Location: " .. TARGET .. "\r\n")
io.write("Cache-Control: no-store, no-cache, must-revalidate\r\n")
io.write("Connection: close\r\n\r\n")
