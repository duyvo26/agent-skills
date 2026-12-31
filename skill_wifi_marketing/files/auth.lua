#!/usr/bin/lua

local TARGET = "https://vuonsamvodung.com/"
local ADMIN_MAC = "00:e0:0d:02:58:fe"
local IPT = "/usr/sbin/iptables"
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

io.write("Status: 302 Found\r\n")
io.write("Location: " .. TARGET .. "\r\n")
io.write("Cache-Control: no-store, no-cache, must-revalidate\r\n")
io.write("Connection: close\r\n\r\n")
