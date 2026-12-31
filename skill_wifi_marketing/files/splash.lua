#!/usr/bin/lua

local ip = os.getenv("REMOTE_ADDR") or ""
local mac = ""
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
local qmac = (os.getenv("QUERY_STRING") or ""):match("mac=([%x:]+)")
if mac == "" and qmac then mac = qmac:lower() end
if not mac:match("^%x%x:%x%x:%x%x:%x%x:%x%x:%x%x$") then mac = "" end

local ua = os.getenv("HTTP_USER_AGENT") or ""
local is_mobile = ua:match("iPhone") or ua:match("iPad") or ua:match("iPod")
	or ua:match("Android") or ua:match("Mobile") or ua:match("Windows Phone")
	or ua:match("Opera Mini") or ua:match("IEMobile")
local hint = is_mobile
	and "Sau khi bấm Kết nối, bạn có thể đóng cửa sổ này và sử dụng Internet."
	or "Sau khi bấm Kết nối, trang chủ vuonsamvodung.com sẽ tự động mở."

local products = {
	{ "Trà Gừng Đen Vườn Hoa Sâm Võ Dũng", "Đặc sản Vĩnh Long · Hộp 15 túi lọc", "60,000đ", "/img/p1.jpg",
		{ "Mỡ máu", "Dạ dày / trào ngược", "Xương khớp", "Cục máu đông" } },
	{ "Trà Hoa Nhân Sâm Bố Chính - Võ Dũng", "Hộp 15 túi lọc · 1,7g/túi · OCOP 3 sao", "70,000đ", "/img/p2.jpg",
		{ "Mất ngủ / dễ ngủ", "Huyết áp", "Tiểu đường", "Kinh nguyệt", "Dẻo dai" } },
	{ "Trà Cây Thuốc Dòi Tím", "Túi lọc · Hộp 15 gói", "40,000đ", "/img/p3.jpg",
		{ "Ho lâu năm", "Ho lao", "Viêm họng", "Mát gan", "Thông tiếu", "Thông sữa" } },
}

local cards = ""
for _, p in ipairs(products) do
	local chips = ""
	for _, s in ipairs(p[5]) do
		chips = chips .. '<span class="chip">' .. s .. '</span>'
	end
	cards = cards ..
		'<article class="card">' ..
			'<div class="thumb"><img src="' .. p[4] .. '" alt="' .. p[1] .. '"></div>' ..
			'<div class="info">' ..
				'<span class="tag">Sản phẩm OCOP</span>' ..
				'<div class="pname">' .. p[1] .. '</div>' ..
				'<div class="psub">' .. p[2] .. '</div>' ..
				'<div class="suplabel">Hỗ trợ:</div>' ..
				'<div class="chips">' .. chips .. '</div>' ..
				'<div class="price">' .. p[3] .. '</div>' ..
			'</div>' ..
		'</article>'
end

io.write("Content-Type: text/html; charset=utf-8\r\n")
io.write("Cache-Control: no-store, no-cache, must-revalidate\r\n")
io.write("Pragma: no-cache\r\n\r\n")

io.write([[
<!DOCTYPE html>
<html lang="vi">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Kết nối WiFi - Trà Hoa Sâm Võ Dũng | OCOP Trà Ôn</title>
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link href="https://fonts.googleapis.com/css2?family=Be+Vietnam+Pro:wght@400;500;600;700;800&family=Lora:wght@600;700&display=swap" rel="stylesheet">
<style>
:root{--red:#c81e1e;--red-dark:#991b1b;--gold-light:#fbbf24;--brown:#3f2410;--ink:#1f2937;--muted:#6b7280;--cream:#fffbf2;--line:#ece3d3}
*{box-sizing:border-box;margin:0;padding:0}
body{font-family:'Be Vietnam Pro',-apple-system,BlinkMacSystemFont,'Segoe UI',Arial,sans-serif;background:var(--cream);color:var(--ink);line-height:1.5}
a{text-decoration:none;color:inherit}
.wrap{max-width:960px;margin:0 auto;padding:0 16px}
header{background:#fff;border-bottom:1px solid var(--line)}
.hrow{display:flex;align-items:center;gap:12px;padding:12px 0}
.logo{width:46px;height:46px;object-fit:contain;border-radius:8px;background:#3f2410;flex:none}
.brand strong{display:block;font-family:Lora,Georgia,serif;font-size:16px;color:var(--brown);line-height:1.2}
.brand small{display:block;font-size:10px;font-weight:700;letter-spacing:1.4px;text-transform:uppercase;color:var(--red)}
.wifibadge{margin-left:auto;background:#fff1f1;color:var(--red);border:1px solid #fecaca;font-size:11px;font-weight:700;padding:6px 10px;border-radius:999px;white-space:nowrap}
.hero{background:linear-gradient(135deg,#3f2410 0%,#7c2d12 60%,#c81e1e 140%);color:#fff;padding:34px 0 38px;position:relative;overflow:hidden}
.hero:after{content:'';position:absolute;right:-60px;top:-60px;width:240px;height:240px;border-radius:50%;background:radial-gradient(circle,rgba(251,191,36,.28),transparent 70%)}
html{scroll-behavior:smooth}
.hero .kicker{display:inline-block;font-size:11px;font-weight:700;letter-spacing:1.6px;text-transform:uppercase;color:var(--gold-light);border:1px solid rgba(251,191,36,.5);padding:5px 12px;border-radius:999px;margin-bottom:14px}
.hero h1{font-family:Lora,Georgia,serif;font-size:28px;line-height:1.28;max-width:680px;margin-bottom:10px}
.hero h1 em{font-style:normal;color:var(--gold-light)}
.hero p{font-size:14px;color:rgba(255,255,255,.88);max-width:640px;margin-bottom:14px}
.benefits{display:flex;flex-wrap:wrap;gap:8px;margin:0 0 16px;position:relative;z-index:1}
.benefits span{display:inline-flex;align-items:center;gap:6px;background:rgba(255,255,255,.13);border:1px solid rgba(251,191,36,.5);color:#fff;font-size:12px;font-weight:700;padding:7px 11px;border-radius:999px}
.benefits span:before{content:'\2726';color:var(--gold-light);font-size:11px;line-height:1}
.steps{display:flex;gap:10px;flex-wrap:wrap;position:relative;z-index:1}
.step{display:flex;align-items:center;gap:9px;background:rgba(0,0,0,.28);border:1px solid rgba(255,255,255,.4);border-radius:14px;padding:10px 14px;font-size:14px;font-weight:700;color:#fff}
.step .num{width:24px;height:24px;border-radius:50%;background:#fbbf24;color:#3f2410;display:flex;align-items:center;justify-content:center;font-size:14px;font-weight:800;flex:none}
.step .arr{display:inline-block;font-size:20px;line-height:1;animation:bob 1.2s ease-in-out infinite}
.scroll-cue{position:fixed;left:50%;bottom:14px;transform:translateX(-50%);z-index:9;display:flex;align-items:center;justify-content:center;gap:8px;background:#c81e1e;color:#fff;border:2px solid #fbbf24;border-radius:999px;padding:11px 16px;font-size:14px;font-weight:800;text-align:center;box-shadow:0 10px 28px rgba(0,0,0,.35);max-width:94vw;animation:cuePulse 1.6s ease-in-out infinite}
.scroll-cue .arr{display:inline-block;font-size:21px;line-height:1;animation:bob 1.1s ease-in-out infinite}
.scroll-cue.hide{display:none}
@keyframes cuePulse{0%,100%{box-shadow:0 10px 28px rgba(0,0,0,.35),0 0 0 0 rgba(251,191,36,.65)}50%{box-shadow:0 10px 28px rgba(0,0,0,.35),0 0 0 11px rgba(251,191,36,0)}}
@keyframes bob{0%,100%{transform:translateY(-2px)}50%{transform:translateY(4px)}}
.cta{background:linear-gradient(135deg,#2c1608,#7f1d1d);color:#fff;text-align:center;padding:30px 16px 36px;margin-top:26px}
.cta h2{font-family:Lora,Georgia,serif;font-size:20px;margin-bottom:6px}
.cta p{font-size:13px;color:rgba(255,255,255,.85);margin-bottom:18px}
.btn-main{display:inline-flex;align-items:center;justify-content:center;gap:8px;background:linear-gradient(135deg,#fbbf24,#f59e0b);color:#3f2410;font-size:17px;font-weight:800;padding:15px 40px;border-radius:12px;box-shadow:0 10px 28px -10px rgba(251,191,36,.8);position:relative;z-index:1;transition:transform .1s}
.btn-main:hover{background:linear-gradient(135deg,#fcd34d,#fbbf24)}
.btn-main:active{transform:translateY(1px)}
.hint{margin-top:14px;font-size:12px;color:rgba(255,255,255,.75)}
section{padding:28px 0 10px}
.shead{display:flex;align-items:flex-end;justify-content:space-between;gap:12px;margin-bottom:16px}
.shead h2{font-family:Lora,Georgia,serif;font-size:20px;color:var(--brown)}
.shead p{font-size:12px;color:var(--muted);margin-top:3px}
.shead a{font-size:12px;font-weight:700;color:var(--red);white-space:nowrap}
.grid{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:12px}
@media(min-width:680px){.grid{grid-template-columns:repeat(3,minmax(0,1fr));gap:16px}}
.card{background:#fff;border:1px solid var(--line);border-radius:14px;overflow:hidden;display:flex;flex-direction:column;box-shadow:0 2px 10px rgba(63,36,16,.04)}
.thumb{aspect-ratio:1/1;background:linear-gradient(135deg,#f6ede0,#efe2cc);display:flex;align-items:center;justify-content:center;overflow:hidden}
.thumb img{width:100%;height:100%;object-fit:cover}
.info{padding:12px;display:flex;flex-direction:column;flex:1}
.tag{font-size:9px;font-weight:700;letter-spacing:1px;text-transform:uppercase;color:#a06a34}
.pname{font-size:13px;font-weight:700;color:var(--ink);line-height:1.35;margin:5px 0 2px}
.psub{font-size:10px;color:var(--muted);margin:0 0 6px;line-height:1.3}
.suplabel{font-size:10px;font-weight:700;color:#3f2410;margin-bottom:4px}
.chips{display:flex;flex-wrap:wrap;gap:4px;margin-bottom:8px}
.chip{background:#fff1f1;border:1px solid #fecaca;color:#991b1b;font-size:10px;font-weight:700;line-height:1.2;padding:3px 6px;border-radius:999px}
.price{font-size:15px;font-weight:800;color:var(--red);margin-top:auto}
.note-support{font-size:10px;color:var(--muted);text-align:center;margin:12px 0 0;line-height:1.4}
.promo{display:flex;align-items:center;justify-content:center;gap:8px;background:#fff7e6;border:1.5px dashed #f59e0b;border-radius:14px;padding:12px 14px;margin:14px 0 0;color:#7c2d12;font-size:15px;font-weight:800;text-align:center}
.promo .gift{font-size:20px;line-height:1}
footer{margin-top:26px;background:#3f2410;color:#fff;padding:22px 0;font-size:12px}
.frow{display:flex;flex-wrap:wrap;justify-content:space-between;gap:10px;align-items:center}
footer b{color:var(--gold-light)}
footer a{text-decoration:underline;text-underline-offset:3px}
</style>
</head>
<body>
<header>
	<div class="wrap hrow">
		<img class="logo" src="/img/logo.webp" alt="Trà Hoa Sâm Võ Dũng">
		<div class="brand">
			<strong>Trà Hoa Sâm Võ Dũng</strong>
			<small>OCOP Trà Ôn &middot; Vườn Hoa Sâm</small>
		</div>
		<span class="wifibadge">WiFi: OCOP TRÀ ÔN FREE</span>
	</div>
</header>

<div class="hero">
	<div class="wrap">
		<span class="kicker">WiFi miễn phí &middot; Trà Ôn</span>
		<h1>Thảo dược Việt <em>nâng đỡ sức khỏe</em> mỗi ngày</h1>
		<p>Trà Hoa Nhân Sâm Bố Chính, Trà Gừng Đen &amp; Trà Cây Thuốc Dòi Tím &mdash; OCOP 3 sao Trà Ôn, Vườn Hoa Sâm Võ Dũng.</p>
		<div class="benefits">
			<span>Hỗ trợ mất ngủ</span>
			<span>Dạ dày / trào ngược</span>
			<span>Huyết áp</span>
			<span>Xương khớp</span>
			<span>Mỡ máu</span>
			<span>Ho / viêm họng</span>
			<span>Mát gan</span>
		</div>
		<div class="steps">
			<div class="step"><span class="num">1</span> Kéo xuống cuối trang <span class="arr">&#8595;</span></div>
			<div class="step"><span class="num">2</span> Bấm nút vàng <strong>KẾT NỐI WIFI</strong></div>
		</div>
	</div>
</div>

<a href="#ketnoi" class="scroll-cue" id="scrollCue"><span class="arr">&#8595;</span> Kéo xuống để kết nối WiFi</a>

<section>
	<div class="wrap">
		<div class="grid">
]] .. cards .. [[
		</div>
		<div class="promo"><span class="gift">&#127873;</span> Khuyến mãi: Mua nhiều được tặng quà!</div>
		<p class="note-support">Thông tin công dụng mang tính tham khảo từ sản phẩm; đây là thảo dược hỗ trợ, không thay thế thuốc chữa bệnh.</p>
	</div>
</section>

<div class="cta" id="ketnoi">
	<div class="wrap">
		<h2>Bấm nút bên dưới để kết nối WiFi</h2>
		<p>WiFi miễn phí OCOP TRÀ ÔN FREE &mdash; bấm xong là dùng Internet được ngay</p>
		<a class="btn-main" href="/cgi-bin/auth?mac=]] .. mac .. [[">KẾT NỐI WIFI &rarr;</a>
		<div class="hint">]] .. hint .. [[</div>
	</div>
</div>

<footer>
	<div class="wrap frow">
		<div>Cần tư vấn sản phẩm? Hotline <b>0907 73 73 09</b> &middot; Cửa hàng OCOP xã Trà Ôn</div>
		<div><a href="https://vuonsamvodung.com/" target="_blank" rel="noopener">vuonsamvodung.com</a></div>
	</div>
</footer>
<script>
(function(){var c=document.getElementById('scrollCue'),t=document.getElementById('ketnoi');if(!c||!t)return;function u(){var r=t.getBoundingClientRect();if(r.top<window.innerHeight-70)c.className='scroll-cue hide';else c.className='scroll-cue'}window.addEventListener('scroll',u,{passive:true});u()})();
</script>
</body>
</html>
]])
